import Foundation
import Testing
@testable import YakinKit

@Suite struct InviteCodeTests {
    @Test func normalizesAndValidates() {
        #expect(InviteCode.normalize(" abc-234 ") == "ABC234")
        #expect(InviteCode.isValid("abc 234"))
        #expect(!InviteCode.isValid("ABC23"))
        #expect(!InviteCode.isValid("ABC2345"))
        #expect(!InviteCode.isValid("ABO234"), "O is not in the alphabet")
        #expect(!InviteCode.isValid("AB1234"), "1 is not in the alphabet")
        #expect(InviteCode.formatted("abc234") == "ABC 234")
    }

    @Test func extractsCodeFromPastedMessages() {
        #expect(InviteCode.extract(from: "Yakın'da benimle eşleş! Kodum: KZ7QPM 💌 https://apps.apple.com/app/id1") == "KZ7QPM")
        #expect(InviteCode.extract(from: "kod: kz7 qpm") == "KZ7QPM")
        #expect(InviteCode.extract(from: "no code here") == nil)
        #expect(InviteCode.extract(from: "ABCDEFGH") == nil)
    }

    @Test func acceptInviteResponseMapsServerCodes() throws {
        let ok = try JSONDecoder().decode(AcceptInviteResponse.self, from: Data(#"{"couple_id":"84c5114a-8ba3-49ad-8797-0fdd02de5a5b"}"#.utf8))
        #expect(try ok.result().get() == UUID(uuidString: "84c5114a-8ba3-49ad-8797-0fdd02de5a5b"))
        let failure = try JSONDecoder().decode(AcceptInviteResponse.self, from: Data(#"{"error":"invite_expired"}"#.utf8))
        #expect(failure.result() == .failure(.inviteExpired))
        #expect(PairingError(code: "rate_limited") == .rateLimited)
        #expect(PairingError(code: "mystery") == .unknown("mystery"))
        #expect(PairingError.inviteUsed.localizationKey == "pairing.error.used")
    }
}

@Suite struct PostDraftTests {
    @Test func photoCaptionRules() throws {
        #expect(try PostDraft.photo(caption: "  ").validated().caption == nil)
        #expect(try PostDraft.photo(caption: " kahve ").validated().caption == "kahve")
        #expect(throws: PostDraftError.captionTooLong) { try PostDraft.photo(caption: String(repeating: "a", count: 41)).validated() }
        #expect(try PostDraft.photo(caption: String(repeating: "a", count: 40)).validated().caption?.count == 40)
    }

    @Test func noteRules() throws {
        #expect(throws: PostDraftError.emptyNote) { try PostDraft.note(text: " \n ", style: .peach).validated() }
        #expect(throws: PostDraftError.noteTooLong) { try PostDraft.note(text: String(repeating: "ş", count: 281), style: .peach).validated() }
        let result = try PostDraft.note(text: " selam ", style: .sky).validated()
        #expect(result.caption == "selam" && result.noteStyle == .sky)
    }

    @Test func lengthsCountUnicodeScalarsLikePostgres() {
        // A family emoji is one Character but five scalars; Postgres counts five.
        let family = "👨‍👩‍👧"
        #expect(family.count == 1)
        #expect(PostLimits.length(family) == 5)
        #expect(PostLimits.clamp("ab" + family + "cd", to: 4) == "ab", "never splits a character")
        #expect(PostLimits.clamp("kahve", to: 40) == "kahve")
    }
}

@Suite struct AppPhaseTests {
    let me = Profile(id: SampleData.meID, displayName: "Deniz")
    let partner = Profile(id: SampleData.partnerID, displayName: "Elif")

    @Test func derivesEachPhase() {
        #expect(AppPhase.derive(userID: nil, profile: nil, couple: nil, partner: nil) == .signedOut)
        #expect(AppPhase.derive(userID: me.id, profile: nil, couple: nil, partner: nil) == .needsProfile(userID: me.id))
        #expect(AppPhase.derive(userID: me.id, profile: me, couple: nil, partner: nil) == .pairing(me: me, pendingCouple: nil))

        let pending = Couple(id: UUID(), userA: me.id, status: .pending)
        #expect(AppPhase.derive(userID: me.id, profile: me, couple: pending, partner: nil) == .pairing(me: me, pendingCouple: pending))

        let active = Couple(id: UUID(), userA: me.id, userB: partner.id, status: .active)
        #expect(AppPhase.derive(userID: me.id, profile: me, couple: active, partner: partner) == .paired(me: me, couple: active, partner: partner))
        // Active but partner profile not loaded yet: stay on pairing rather than crash.
        #expect(AppPhase.derive(userID: me.id, profile: me, couple: active, partner: nil) == .pairing(me: me, pendingCouple: nil))

        let ended = Couple(id: UUID(), userA: me.id, userB: partner.id, status: .ended)
        #expect(AppPhase.derive(userID: me.id, profile: me, couple: ended, partner: partner) == .pairing(me: me, pendingCouple: nil))
    }
}

@Suite struct MemoryGroupingTests {
    @Test func groupsByMonthInCoupleTimeZoneNewestFirst() {
        let istanbul = TimeZone(identifier: "Europe/Istanbul")!
        func post(_ iso: String) -> Post {
            Post(id: UUID(), coupleID: UUID(), senderID: UUID(), kind: .note, caption: "x", createdAt: PostgresTimestamp.parse(iso)!)
        }
        // 2026-10-31 22:30 UTC is already November in Istanbul.
        let posts = [post("2026-10-15T10:00:00Z"), post("2026-10-31T22:30:00Z"), post("2026-11-20T10:00:00Z"), post("2026-09-01T10:00:00Z")]
        let sections = MemoryGrouping.sections(posts, in: istanbul)
        #expect(sections.map(\.month.isoString) == ["2026-11-01", "2026-10-01", "2026-09-01"])
        #expect(sections[0].posts.count == 2)
        #expect(sections[0].posts.first?.createdAt == PostgresTimestamp.parse("2026-11-20T10:00:00Z"), "newest first within a month")
    }
}

@Suite struct ImageSizingTests {
    @Test func scalesLongEdgeWithoutUpscaling() {
        #expect(ImageSizing.scaledSize(width: 4032, height: 3024, maxLongEdge: 1000) == (1000, 750))
        #expect(ImageSizing.scaledSize(width: 3024, height: 4032, maxLongEdge: 1000) == (750, 1000))
        #expect(ImageSizing.scaledSize(width: 800, height: 600, maxLongEdge: 1000) == (800, 600))
        #expect(ImageSizing.scaledSize(width: 0, height: 10, maxLongEdge: 1000) == (0, 0))
        #expect(ImageSizing.scaledSize(width: 10000, height: 1, maxLongEdge: 1000) == (1000, 1))
    }

    @Test func lowersQualityUntilItFits() {
        var tried: [Double] = []
        let data = ImageSizing.encodeFitting(maxBytes: 100) { quality in
            tried.append(quality)
            return Data(count: Int(quality * 200)) // 164, 144, 124, 104, 84 bytes
        }
        #expect(data?.count == 84)
        #expect(tried == ImageSizing.thumbnailQualities)

        let never = ImageSizing.encodeFitting(maxBytes: 10) { _ in Data(count: 50) }
        #expect(never?.count == 50, "returns the smallest attempt when nothing fits")
    }
}
