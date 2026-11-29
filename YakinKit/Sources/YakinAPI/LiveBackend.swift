import Foundation
import Supabase
import YakinKit

/// `BackendClient` backed by Supabase (Auth, PostgREST, Storage, Functions).
///
/// The session is stored in the shared keychain access group, so the widget extension can
/// reuse it later (Phase 2, "seni düşünüyorum" App Intent).
public final class LiveBackend: BackendClient {
    // Internal so integration tests can create email users; the app only signs in with Apple.
    let client: SupabaseClient

    public init(configuration: AppConfiguration) throws {
        guard let url = configuration.supabaseURL, let key = configuration.supabaseAnonKey else {
            throw BackendError.notConfigured
        }
        let decoder = JSONDecoder.yakinBackend()
        client = SupabaseClient(
            supabaseURL: url,
            supabaseKey: key,
            options: SupabaseClientOptions(
                db: .init(decoder: decoder),
                auth: .init(
                    storage: Self.sessionStorage(accessGroup: configuration.keychainAccessGroup),
                    emitLocalSessionAsInitialSession: true
                )
            )
        )
    }

    private static func sessionStorage(accessGroup: String) -> any AuthLocalStorage {
        #if canImport(Security)
        KeychainLocalStorage(service: "app.yakin.session", accessGroup: accessGroup)
        #else
        MemoryAuthStorage()
        #endif
    }

    // MARK: Auth

    public func currentUserID() async -> UUID? {
        // `session` refreshes an expired access token; nil when signed out.
        try? await client.auth.session.user.id
    }

    public func signInWithApple(idToken: String, nonce: String) async throws -> UUID {
        let session = try await client.auth.signInWithIdToken(
            credentials: OpenIDConnectCredentials(provider: .apple, idToken: idToken, nonce: nonce)
        )
        return session.user.id
    }

    public func signOut() async throws {
        try await client.auth.signOut(scope: .local)
    }

    // MARK: Profiles

    public func fetchProfile(id: UUID) async throws -> Profile? {
        let rows: [Profile] = try await client.from("profiles")
            .select("id, display_name, avatar_path, locale, notification_preview")
            .eq("id", value: id)
            .limit(1)
            .execute()
            .value
        return rows.first
    }

    public func createProfile(_ profile: Profile) async throws {
        struct Insert: Encodable {
            var id: UUID
            var display_name: String
            var locale: String
        }
        do {
            // Plain insert: upsert would need UPDATE on `id`, which RLS grants do not allow.
            try await client.from("profiles")
                .insert(Insert(id: profile.id, display_name: profile.displayName, locale: profile.locale))
                .execute()
        } catch let error as PostgrestError where error.code == "23505" {
            // Created by an earlier attempt whose response was lost; just apply the name.
            try await updateDisplayName(profile.displayName, userID: profile.id)
        }
    }

    public func updateDisplayName(_ name: String, userID: UUID) async throws {
        try await client.from("profiles").update(["display_name": name]).eq("id", value: userID).execute()
    }

    public func setNotificationPreview(_ enabled: Bool, userID: UUID) async throws {
        try await client.from("profiles").update(["notification_preview": enabled]).eq("id", value: userID).execute()
    }

    // MARK: Couple

    public func fetchOpenCouple() async throws -> Couple? {
        // RLS returns only the caller's pending or active couple.
        let rows: [Couple] = try await client.from("couples")
            .select("id, user_a, user_b, status, relationship_start, timezone, paired_at, created_at")
            .limit(1)
            .execute()
            .value
        return rows.first
    }

    public func createInvite() async throws -> Invite {
        do {
            let rows: [Invite] = try await client.rpc("create_invite").execute().value
            guard let invite = rows.first else { throw BackendError.server("no_invite") }
            return invite
        } catch let error as PostgrestError {
            throw PairingError(code: error.message)
        }
    }

    public func acceptInvite(code: String) async throws -> Result<UUID, PairingError> {
        let response: AcceptInviteResponse = try await client
            .rpc("accept_invite", params: ["p_code": code])
            .execute()
            .value
        return response.result()
    }

    public func setRelationshipStart(_ date: LocalDate?, coupleID: UUID) async throws {
        struct Update: Encodable { var relationship_start: LocalDate? }
        try await client.from("couples").update(Update(relationship_start: date)).eq("id", value: coupleID).execute()
    }

    public func setTimeZone(_ identifier: String, coupleID: UUID) async throws {
        try await client.from("couples").update(["timezone": identifier]).eq("id", value: coupleID).execute()
    }

    public func endCouple() async throws {
        try await client.rpc("end_my_couple").execute()
    }

    // MARK: Posts

    private static let postColumns = "id, couple_id, sender_id, kind, media_path, thumb_path, caption, note_style, is_surprise, opened_at, created_at"

    public func fetchPosts(coupleID: UUID, before: Date?, limit: Int) async throws -> [Post] {
        var query = client.from("posts").select(Self.postColumns).eq("couple_id", value: coupleID)
        if let before {
            // Microsecond cursor: see PostgresTimestamp.string(from:).
            query = query.lt("created_at", value: PostgresTimestamp.string(from: before))
        }
        return try await query.order("created_at", ascending: false).limit(limit).execute().value
    }

    public func latestPost(from senderID: UUID, coupleID: UUID) async throws -> Post? {
        let rows: [Post] = try await client.from("posts")
            .select(Self.postColumns)
            .eq("couple_id", value: coupleID)
            .eq("sender_id", value: senderID)
            .order("created_at", ascending: false)
            .limit(1)
            .execute()
            .value
        return rows.first
    }

    public func uploadImage(_ jpeg: Data, path: String) async throws {
        _ = try await client.storage.from(StoragePath.bucket).upload(
            path,
            data: jpeg,
            options: FileOptions(contentType: "image/jpeg", upsert: false)
        )
    }

    public func insertPost(_ post: NewPost) async throws -> Post {
        try await client.from("posts")
            .insert(post)
            .select(Self.postColumns)
            .single()
            .execute()
            .value
    }

    public func signedURLs(for paths: [String], expiresIn seconds: Int) async throws -> [String: URL] {
        guard !paths.isEmpty else { return [:] }
        let results = try await client.storage.from(StoragePath.bucket).createSignedURLs(paths: paths, expiresIn: seconds)
        var urls: [String: URL] = [:]
        for result in results {
            if case .success(let path, let url) = result { urls[path] = url }
        }
        return urls
    }

    public func downloadImage(path: String) async throws -> Data {
        try await client.storage.from(StoragePath.bucket).download(path: path)
    }

    // MARK: Devices & account

    public func registerDevice(_ registration: DeviceRegistration) async throws {
        struct Params: Encodable {
            var p_apns_token: String
            var p_apns_environment: String
            var p_widget_push_token: String?
            var p_app_version: String?
            var p_locale: String?
        }
        try await client.rpc("register_device", params: Params(
            p_apns_token: registration.apnsToken,
            p_apns_environment: registration.environment.rawValue,
            p_widget_push_token: registration.widgetPushToken,
            p_app_version: registration.appVersion,
            p_locale: registration.locale
        )).execute()
    }

    public func deleteAccount() async throws {
        try await client.functions.invoke("delete-account", options: FunctionInvokeOptions(method: .post))
        try? await client.auth.signOut(scope: .local)
    }
}

#if !canImport(Security)
/// Session storage for platforms without a keychain (Linux builds and tests only).
final class MemoryAuthStorage: AuthLocalStorage, @unchecked Sendable {
    private var values: [String: Data] = [:]
    private let lock = NSLock()

    func store(key: String, value: Data) throws {
        lock.withLock { values[key] = value }
    }

    func retrieve(key: String) throws -> Data? {
        lock.withLock { values[key] }
    }

    func remove(key: String) throws {
        lock.withLock { values[key] = nil }
    }
}
#endif
