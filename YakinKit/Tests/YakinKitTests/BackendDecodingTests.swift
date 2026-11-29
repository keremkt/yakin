import Foundation
import Testing
@testable import YakinKit

@Suite struct PostgresTimestampTests {
    private func iso(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    @Test func parsesPostgresFormats() throws {
        let expected = iso("2026-11-28T21:15:30Z")
        #expect(PostgresTimestamp.parse("2026-11-28T21:15:30Z") == expected)
        #expect(PostgresTimestamp.parse("2026-11-28T21:15:30+00:00") == expected)
        #expect(PostgresTimestamp.parse("2026-11-29T00:15:30+03:00") == expected)
        #expect(PostgresTimestamp.parse("2026-11-29 00:15:30+03") == expected)
        #expect(PostgresTimestamp.parse("2026-11-28T16:15:30-05:00") == expected)
        let micro = try #require(PostgresTimestamp.parse("2026-11-28T21:15:30.123456+00:00"))
        #expect(abs(micro.timeIntervalSince(expected) - 0.123456) < 0.000_001)
        #expect(PostgresTimestamp.parse("2026-11-28T21:15:30") == expected, "no offset means UTC")
    }

    @Test func formatsWithMicrosecondsAndRoundTrips() throws {
        let raw = "2026-11-28T21:15:30.123456+00:00"
        let date = try #require(PostgresTimestamp.parse(raw))
        #expect(PostgresTimestamp.string(from: date) == "2026-11-28T21:15:30.123456Z")
        #expect(PostgresTimestamp.parse(PostgresTimestamp.string(from: date)) .map { abs($0.timeIntervalSince(date)) < 0.000_001 } == true)
        // A millisecond formatter would round .999600 up to the next second.
        let nearSecond = try #require(PostgresTimestamp.parse("2026-11-28T21:15:30.999600Z"))
        #expect(PostgresTimestamp.string(from: nearSecond) == "2026-11-28T21:15:30.999600Z")
        let carry = try #require(PostgresTimestamp.parse("2026-12-31T23:59:59.9999996Z"))
        #expect(PostgresTimestamp.string(from: carry) == "2027-01-01T00:00:00.000000Z")
    }

    @Test(arguments: ["", "2026-11-28", "2026-13-01T00:00:00Z", "2026-11-28T25:00:00Z", "2026-11-28T21:15:30.Z", "2026-11-28T21:15:30+0", "2026-11-28T21:15:30Zjunk"])
    func rejectsGarbage(_ s: String) {
        #expect(PostgresTimestamp.parse(s) == nil)
    }
}

@Suite struct DomainModelTests {
    @Test func decodesPostgrestRows() throws {
        let json = """
        [{"id":"84c5114a-8ba3-49ad-8797-0fdd02de5a5b","user_a":"7cb04310-8cf2-484b-aa76-da8ba13c1295","user_b":null,
          "status":"pending","relationship_start":"2024-02-14","timezone":"Europe/Istanbul","paired_at":null,
          "created_at":"2026-11-28T23:27:53.036686+00:00","premium_until":null}]
        """
        let couples = try JSONDecoder.yakinBackend().decode([Couple].self, from: Data(json.utf8))
        let couple = try #require(couples.first)
        #expect(couple.status == .pending)
        #expect(couple.userB == nil)
        #expect(couple.relationshipStart == LocalDate(year: 2024, month: 2, day: 14))
        #expect(couple.partnerID(of: couple.userA) == nil)

        let post = try JSONDecoder.yakinBackend().decode(Post.self, from: Data("""
        {"id":"10000000-0000-0000-0000-000000000001","couple_id":"84c5114a-8ba3-49ad-8797-0fdd02de5a5b",
         "sender_id":"7cb04310-8cf2-484b-aa76-da8ba13c1295","kind":"note","media_path":null,"thumb_path":null,
         "caption":"selam","note_style":"sage","is_surprise":false,"opened_at":null,"created_at":"2026-11-28T23:30:00Z"}
        """.utf8))
        #expect(post.kind == .note && post.noteStyle == .sage)
        #expect(post.summary().caption == "selam")
    }

    @Test func profileEncodesSnakeCase() throws {
        let profile = Profile(id: SampleData.meID, displayName: "Deniz")
        let json = String(decoding: try JSONEncoder().encode(profile), as: UTF8.self)
        #expect(json.contains("\"display_name\":\"Deniz\""))
        #expect(json.contains("\"notification_preview\":true"))
    }

    @Test func storagePathsMatchPolicies() {
        let couple = UUID(uuidString: "84C5114A-8BA3-49AD-8797-0FDD02DE5A5B")!
        let post = UUID(uuidString: "10000000-0000-0000-0000-00000000000A")!
        #expect(StoragePath.thumbnail(coupleID: couple, postID: post) == "couples/84c5114a-8ba3-49ad-8797-0fdd02de5a5b/posts/10000000-0000-0000-0000-00000000000a/thumb.jpg")
        #expect(StoragePath.fullImage(coupleID: couple, postID: post).hasSuffix("/full.jpg"))
        #expect(StoragePath.avatar(userID: couple) == "users/84c5114a-8ba3-49ad-8797-0fdd02de5a5b/avatar.jpg")
    }

    @Test func hexRoundTrip() {
        let data = Data([0x00, 0x0f, 0xa1, 0xff])
        #expect(data.hexString == "000fa1ff")
        #expect(Data(hexString: "000FA1ff") == data)
        #expect(Data(hexString: "abc") == nil)
        #expect(Data(hexString: "zz") == nil)
    }
}

@Suite struct PushPayloadTests {
    private func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    @Test func decodesPhotoPushFromServerFixture() throws {
        let payload = try #require(PushPayload(apnsPayload: try fixture("push_post_photo")))
        guard case .post(let push) = payload else { Issue.record("expected post"); return }
        #expect(push.post.id == UUID(uuidString: "10000000-0000-0000-0000-000000000001"))
        #expect(push.post.kind == .photo)
        #expect(push.post.caption == "kahve molası ☕️")
        #expect(push.senderName == "Elif")
        #expect(push.preview)
        #expect(push.thumbnailURL?.host == "example.supabase.co")
        #expect(push.post.createdAt == PostgresTimestamp.parse("2026-11-28T21:15:30.123456+00:00"))
    }

    @Test func decodesNotePush() throws {
        guard case .post(let push) = try #require(PushPayload(apnsPayload: try fixture("push_post_note"))) else {
            Issue.record("expected post"); return
        }
        #expect(push.post.kind == .note)
        #expect(push.post.noteStyle == .sage)
        #expect(push.thumbnailURL == nil)
    }

    @Test func decodesPartnerJoinedAndCoupleEnded() throws {
        let joined = try #require(PushPayload(apnsPayload: try fixture("push_partner_joined")))
        #expect(joined == .partnerJoined(
            coupleID: UUID(uuidString: "20000000-0000-0000-0000-000000000002")!,
            partner: Member(id: UUID(uuidString: "30000000-0000-0000-0000-000000000003")!, displayName: "Elif")
        ))
        let ended = try #require(PushPayload(apnsPayload: try fixture("push_couple_ended")))
        #expect(ended == .coupleEnded(coupleID: UUID(uuidString: "20000000-0000-0000-0000-000000000002")!))
    }

    @Test func decodesFromUserInfo() throws {
        let object = try JSONSerialization.jsonObject(with: try fixture("push_couple_ended")) as! [String: Any]
        let userInfo: [AnyHashable: Any] = object.reduce(into: [:]) { $0[$1.key] = $1.value }
        #expect(PushPayload(userInfo: userInfo) != nil)
    }

    @Test func ignoresUnknownAndFuturePayloads() {
        #expect(PushPayload(apnsPayload: Data(#"{"aps":{}}"#.utf8)) == nil)
        #expect(PushPayload(apnsPayload: Data(#"{"yakin":{"v":1,"type":"nudge"}}"#.utf8)) == nil)
        #expect(PushPayload(apnsPayload: Data(#"{"yakin":{"v":2,"type":"couple_ended","couple_id":"20000000-0000-0000-0000-000000000002"}}"#.utf8)) == nil)
    }
}
