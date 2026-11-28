import Foundation

/// Everything the app needs from the backend. The live implementation (YakinAPI) uses
/// supabase-swift; `InMemoryBackend` backs previews and tests.
public protocol BackendClient: Sendable {
    // Auth
    func currentUserID() async -> UUID?
    func signInWithApple(idToken: String, nonce: String) async throws -> UUID
    func signOut() async throws

    // Profiles
    func fetchProfile(id: UUID) async throws -> Profile?
    func createProfile(_ profile: Profile) async throws
    func updateDisplayName(_ name: String, userID: UUID) async throws
    func setNotificationPreview(_ enabled: Bool, userID: UUID) async throws

    // Couple
    /// The caller's pending or active couple.
    func fetchOpenCouple() async throws -> Couple?
    func createInvite() async throws -> Invite
    func acceptInvite(code: String) async throws -> Result<UUID, PairingError>
    func setRelationshipStart(_ date: LocalDate?, coupleID: UUID) async throws
    func setTimeZone(_ identifier: String, coupleID: UUID) async throws
    func endCouple() async throws

    // Posts
    func fetchPosts(coupleID: UUID, before: Date?, limit: Int) async throws -> [Post]
    func latestPost(from senderID: UUID, coupleID: UUID) async throws -> Post?
    func uploadImage(_ jpeg: Data, path: String) async throws
    func insertPost(_ post: NewPost) async throws -> Post
    /// Short-lived signed URLs keyed by storage path. Missing paths are left out.
    func signedURLs(for paths: [String], expiresIn seconds: Int) async throws -> [String: URL]
    func downloadImage(path: String) async throws -> Data

    // Devices
    func registerDevice(_ registration: DeviceRegistration) async throws

    // Account
    func deleteAccount() async throws
}

public struct NewPost: Encodable, Sendable, Equatable {
    public var id: UUID
    public var coupleID: UUID
    public var kind: PostKind
    public var mediaPath: String?
    public var thumbPath: String?
    public var caption: String?
    public var noteStyle: NoteStyle?
    public var isSurprise: Bool

    public init(
        id: UUID = UUID(),
        coupleID: UUID,
        kind: PostKind,
        mediaPath: String? = nil,
        thumbPath: String? = nil,
        caption: String? = nil,
        noteStyle: NoteStyle? = nil,
        isSurprise: Bool = false
    ) {
        self.id = id
        self.coupleID = coupleID
        self.kind = kind
        self.mediaPath = mediaPath
        self.thumbPath = thumbPath
        self.caption = caption
        self.noteStyle = noteStyle
        self.isSurprise = isSurprise
    }

    enum CodingKeys: String, CodingKey {
        case id
        case coupleID = "couple_id"
        case kind
        case mediaPath = "media_path"
        case thumbPath = "thumb_path"
        case caption
        case noteStyle = "note_style"
        case isSurprise = "is_surprise"
    }
}

public enum APNsEnvironment: String, Codable, Sendable {
    case sandbox, production
}

public struct DeviceRegistration: Sendable, Equatable {
    public var apnsToken: String
    public var environment: APNsEnvironment
    public var widgetPushToken: String?
    public var appVersion: String?
    public var locale: String?

    public init(apnsToken: String, environment: APNsEnvironment, widgetPushToken: String?, appVersion: String?, locale: String?) {
        self.apnsToken = apnsToken
        self.environment = environment
        self.widgetPushToken = widgetPushToken
        self.appVersion = appVersion
        self.locale = locale
    }
}

public enum BackendError: Error, Equatable, Sendable {
    case notSignedIn
    case notConfigured
    case notFound
    case server(String)
}
