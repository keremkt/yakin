import Foundation
import Testing
@testable import YakinAPI
import YakinKit

/// End-to-end check of LiveBackend against a local stack:
///   supabase start
///   YAKIN_INTEGRATION_URL=http://127.0.0.1:54321 YAKIN_INTEGRATION_ANON_KEY=<anon key> swift test
@Suite(.enabled(if: ProcessInfo.processInfo.environment["YAKIN_INTEGRATION_URL"] != nil))
struct LiveBackendIntegrationTests {
    private func makeUser(_ name: String) async throws -> (LiveBackend, UUID) {
        let env = ProcessInfo.processInfo.environment
        let configuration = AppConfiguration(
            appGroupIdentifier: "group.test",
            keychainAccessGroup: "test",
            supabaseURL: URL(string: env["YAKIN_INTEGRATION_URL"]!),
            supabaseAnonKey: env["YAKIN_INTEGRATION_ANON_KEY"]
        )
        let backend = try LiveBackend(configuration: configuration)
        let email = "user-\(UUID().uuidString.prefix(8).lowercased())@integration.local"
        let response = try await backend.client.auth.signUp(email: email, password: "Passw0rd!xyz")
        let userID = response.user.id
        #expect(await backend.currentUserID() == userID)
        try await backend.createProfile(Profile(id: userID, displayName: name))
        // Retrying after a lost response must not fail.
        try await backend.createProfile(Profile(id: userID, displayName: name))
        return (backend, userID)
    }

    @Test func fullCoupleLifecycle() async throws {
        let (ayse, ayseID) = try await makeUser("Ayşe")
        let (burak, burakID) = try await makeUser("Burak")

        #expect(try await ayse.fetchProfile(id: ayseID)?.displayName == "Ayşe")
        #expect(try await ayse.fetchProfile(id: burakID) == nil, "strangers are invisible")
        #expect(try await ayse.fetchOpenCouple() == nil)

        // Invite and join
        let invite = try await ayse.createInvite()
        #expect(InviteCode.isValid(invite.code))
        #expect(try await ayse.createInvite().code == invite.code, "resend returns the same code")
        let pending = try #require(try await ayse.fetchOpenCouple())
        #expect(pending.status == .pending)
        try await ayse.setRelationshipStart(LocalDate(year: 2024, month: 2, day: 14), coupleID: pending.id)
        try await ayse.setTimeZone("Europe/Berlin", coupleID: pending.id)

        #expect(try await burak.acceptInvite(code: "ZZZZZZ") == .failure(.inviteNotFound))
        let joined = try await burak.acceptInvite(code: InviteCode.formatted(invite.code).lowercased())
        #expect(joined == .success(pending.id))

        let couple = try #require(try await burak.fetchOpenCouple())
        #expect(couple.status == .active)
        #expect(couple.relationshipStart == LocalDate(year: 2024, month: 2, day: 14))
        #expect(couple.timeZoneIdentifier == "Europe/Berlin")
        #expect(couple.partnerID(of: burakID) == ayseID)
        #expect(try await burak.fetchProfile(id: ayseID)?.displayName == "Ayşe")

        do {
            _ = try await ayse.createInvite()
            Issue.record("paired user must not get a new invite")
        } catch let error as PairingError {
            #expect(error == .alreadyPaired)
        }

        // Photo post through Storage
        let postID = UUID()
        let thumbPath = StoragePath.thumbnail(coupleID: couple.id, postID: postID)
        let fullPath = StoragePath.fullImage(coupleID: couple.id, postID: postID)
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0] + Array(repeating: 0x42, count: 64))
        try await ayse.uploadImage(jpeg, path: thumbPath)
        try await ayse.uploadImage(jpeg, path: fullPath)
        let photo = try await ayse.insertPost(NewPost(id: postID, coupleID: couple.id, kind: .photo, mediaPath: fullPath, thumbPath: thumbPath, caption: "kahve ☕️"))
        #expect(photo.senderID == ayseID)
        #expect(abs(photo.createdAt.timeIntervalSinceNow) < 60)

        let note = try await ayse.insertPost(NewPost(coupleID: couple.id, kind: .note, caption: "Akşam ararım 🌙", noteStyle: .sage))
        #expect(note.noteStyle == .sage)

        let latest = try #require(try await burak.latestPost(from: ayseID, coupleID: couple.id))
        #expect(latest.id == note.id)
        let page = try await burak.fetchPosts(coupleID: couple.id, before: nil, limit: 1)
        #expect(page.map(\.id) == [note.id])
        let older = try await burak.fetchPosts(coupleID: couple.id, before: note.createdAt, limit: 10)
        #expect(older.map(\.id) == [photo.id])

        let urls = try await burak.signedURLs(for: [thumbPath, "couples/\(couple.id.uuidString.lowercased())/missing.jpg"], expiresIn: 60)
        #expect(urls[thumbPath] != nil)
        #expect(try await burak.downloadImage(path: thumbPath) == jpeg)

        // Preferences and devices
        try await burak.setNotificationPreview(false, userID: burakID)
        #expect(try await burak.fetchProfile(id: burakID)?.notificationPreview == false)
        try await burak.updateDisplayName("Burak K.", userID: burakID)
        #expect(try await ayse.fetchProfile(id: burakID)?.displayName == "Burak K.")
        try await burak.registerDevice(DeviceRegistration(apnsToken: String(repeating: "ab", count: 32), environment: .sandbox, widgetPushToken: "ff", appVersion: "0.1.0", locale: "tr"))

        // End
        try await burak.endCouple()
        #expect(try await ayse.fetchOpenCouple() == nil)
        #expect(try await ayse.fetchProfile(id: burakID) == nil)

        try await ayse.signOut()
        #expect(await ayse.currentUserID() == nil)
    }
}
