import Foundation
import YakinKit

/// A backend that lives in memory, with the same rules as the server where they matter to the UI.
/// Used by SwiftUI previews, the offline demo mode and unit tests.
public actor InMemoryBackend: BackendClient {
    public private(set) var userID: UUID?
    public private(set) var profiles: [UUID: Profile] = [:]
    public private(set) var couple: Couple?
    public private(set) var invite: Invite?
    public private(set) var posts: [Post] = []
    public private(set) var storage: [String: Data] = [:]
    public private(set) var registeredDevices: [DeviceRegistration] = []
    public private(set) var deletedAccount = false
    /// The next call throws this error once (to test failure paths).
    public var failNext: (any Error)?

    public init(userID: UUID? = nil, profiles: [Profile] = [], couple: Couple? = nil, posts: [Post] = []) {
        self.userID = userID
        for profile in profiles { self.profiles[profile.id] = profile }
        self.couple = couple
        self.posts = posts
    }

    public func setFailNext(_ error: (any Error)?) { failNext = error }

    private func check() throws {
        if let error = failNext {
            failNext = nil
            throw error
        }
    }

    private func requireUser() throws -> UUID {
        try check()
        guard let userID else { throw BackendError.notSignedIn }
        return userID
    }

    // MARK: Auth

    public func currentUserID() async -> UUID? { userID }

    public func signInWithApple(idToken: String, nonce: String) async throws -> UUID {
        try check()
        let id = userID ?? UUID()
        userID = id
        return id
    }

    public func signOut() async throws {
        try check()
        userID = nil
    }

    // MARK: Profiles

    public func fetchProfile(id: UUID) async throws -> Profile? {
        try check()
        return profiles[id]
    }

    public func createProfile(_ profile: Profile) async throws {
        let me = try requireUser()
        guard profile.id == me else { throw BackendError.server("profile_for_other_user") }
        profiles[me] = profile
    }

    public func updateDisplayName(_ name: String, userID: UUID) async throws {
        _ = try requireUser()
        profiles[userID]?.displayName = name
    }

    public func setNotificationPreview(_ enabled: Bool, userID: UUID) async throws {
        _ = try requireUser()
        profiles[userID]?.notificationPreview = enabled
    }

    // MARK: Couple

    public func fetchOpenCouple() async throws -> Couple? {
        _ = try requireUser()
        guard let couple, couple.status != .ended else { return nil }
        return couple
    }

    public func createInvite() async throws -> Invite {
        let me = try requireUser()
        if let couple, couple.status == .active { throw PairingError.alreadyPaired }
        if couple == nil || couple?.status == .ended {
            couple = Couple(id: UUID(), userA: me, status: .pending)
        }
        if let invite, invite.expiresAt > .now { return invite }
        let code = String((0..<InviteCode.length).map { _ in InviteCode.alphabet.randomElement()! })
        let newInvite = Invite(code: code, expiresAt: .now.addingTimeInterval(7 * 86_400), coupleID: couple!.id)
        invite = newInvite
        return newInvite
    }

    /// Accepting another user's code is simulated by `simulateJoin(code:)`; here a code only
    /// matches when it equals `acceptableCode`.
    public var acceptableCode: String?
    public var partnerForAcceptedCode: Profile?

    public func setAcceptableCode(_ code: String?, partner: Profile?) {
        acceptableCode = code
        partnerForAcceptedCode = partner
    }

    public func acceptInvite(code: String) async throws -> Result<UUID, PairingError> {
        let me = try requireUser()
        let normalized = InviteCode.normalize(code)
        guard let acceptableCode, normalized == acceptableCode, let inviter = partnerForAcceptedCode else {
            return .failure(.inviteNotFound)
        }
        let start = couple?.status == .pending ? couple?.relationshipStart : nil
        profiles[inviter.id] = inviter
        let joined = Couple(id: UUID(), userA: inviter.id, userB: me, status: .active, relationshipStart: start, pairedAt: .now)
        couple = joined
        invite = nil
        return .success(joined.id)
    }

    public func setRelationshipStart(_ date: LocalDate?, coupleID: UUID) async throws {
        _ = try requireUser()
        guard couple?.id == coupleID else { throw BackendError.notFound }
        couple?.relationshipStart = date
    }

    public func setTimeZone(_ identifier: String, coupleID: UUID) async throws {
        _ = try requireUser()
        guard couple?.id == coupleID else { throw BackendError.notFound }
        couple?.timeZoneIdentifier = identifier
    }

    public func endCouple() async throws {
        _ = try requireUser()
        if couple?.status == .pending {
            couple = nil
            invite = nil
        } else {
            couple?.status = .ended
            posts.removeAll()
            storage = storage.filter { !$0.key.hasPrefix("couples/") }
        }
    }

    // MARK: Posts

    public func fetchPosts(coupleID: UUID, before: Date?, limit: Int) async throws -> [Post] {
        _ = try requireUser()
        return posts
            .filter { post in post.coupleID == coupleID && (before.map { post.createdAt < $0 } ?? true) }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(limit)
            .map { $0 }
    }

    public func latestPost(from senderID: UUID, coupleID: UUID) async throws -> Post? {
        try await fetchPosts(coupleID: coupleID, before: nil, limit: 1000).first { $0.senderID == senderID }
    }

    public func uploadImage(_ jpeg: Data, path: String) async throws {
        _ = try requireUser()
        storage[path] = jpeg
    }

    public func insertPost(_ post: NewPost) async throws -> Post {
        let me = try requireUser()
        guard let couple, couple.id == post.coupleID, couple.status == .active else { throw BackendError.server("not_in_couple") }
        let stored = Post(
            id: post.id, coupleID: post.coupleID, senderID: me, kind: post.kind,
            mediaPath: post.mediaPath, thumbPath: post.thumbPath, caption: post.caption,
            noteStyle: post.noteStyle, isSurprise: post.isSurprise, createdAt: .now
        )
        posts.append(stored)
        return stored
    }

    public func signedURLs(for paths: [String], expiresIn seconds: Int) async throws -> [String: URL] {
        _ = try requireUser()
        return paths.reduce(into: [:]) { result, path in
            if storage[path] != nil { result[path] = URL(string: "memory://\(path)") }
        }
    }

    public func downloadImage(path: String) async throws -> Data {
        _ = try requireUser()
        guard let data = storage[path] else { throw BackendError.notFound }
        return data
    }

    // MARK: Devices & account

    public func registerDevice(_ registration: DeviceRegistration) async throws {
        _ = try requireUser()
        registeredDevices.append(registration)
    }

    public func deleteAccount() async throws {
        let me = try requireUser()
        profiles[me] = nil
        couple = nil
        posts.removeAll()
        userID = nil
        deletedAccount = true
    }

    // MARK: Simulation helpers

    /// The partner joins the pending invite.
    public func simulatePartnerJoined(_ partner: Profile) {
        guard var current = couple, current.status == .pending else { return }
        profiles[partner.id] = partner
        current.userB = partner.id
        current.status = .active
        current.pairedAt = .now
        couple = current
    }

    /// The partner sends a post. Photos get a stored thumbnail and full image.
    @discardableResult
    public func simulatePartnerPost(
        kind: PostKind = .note,
        caption: String? = "Akşam ararım 🌙",
        noteStyle: NoteStyle = .peach,
        image: Data? = nil,
        at date: Date = .now
    ) -> Post? {
        guard let couple, couple.status == .active, let me = userID, let partner = couple.partnerID(of: me) else { return nil }
        let id = UUID()
        var post = Post(id: id, coupleID: couple.id, senderID: partner, kind: kind, caption: caption, noteStyle: kind == .note ? noteStyle : nil, createdAt: date)
        if kind != .note {
            post.thumbPath = StoragePath.thumbnail(coupleID: couple.id, postID: id)
            post.mediaPath = StoragePath.fullImage(coupleID: couple.id, postID: id)
            storage[post.thumbPath!] = image ?? Data("partner-thumb".utf8)
            storage[post.mediaPath!] = image ?? Data("partner-full".utf8)
        }
        posts.append(post)
        return post
    }
}
