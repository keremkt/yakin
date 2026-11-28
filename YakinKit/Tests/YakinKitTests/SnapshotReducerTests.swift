import Foundation
import Testing
@testable import YakinKit

@Suite struct SnapshotReducerTests {
    let me = Profile(id: SampleData.meID, displayName: "Deniz")
    let partner = Profile(id: SampleData.partnerID, displayName: "Elif")

    private func postPush(id: UUID = UUID(), at date: Date, name: String = "Elif") -> PushPayload {
        .post(.init(
            post: PostSummary(id: id, senderID: SampleData.partnerID, kind: .photo, caption: nil, createdAt: date),
            senderName: name,
            thumbnailURL: URL(string: "https://example.com/t.jpg"),
            preview: true
        ))
    }

    @Test func buildsFromBackendState() {
        let active = Couple(id: UUID(), userA: me.id, userB: partner.id, status: .active, relationshipStart: SampleData.relationshipStart, timeZoneIdentifier: "Europe/Berlin")
        let snapshot = SnapshotReducer.snapshot(me: me, couple: active, partner: partner, latestPartnerPost: SampleData.notePost())
        #expect(snapshot.pairing == .paired)
        #expect(snapshot.partner?.displayName == "Elif")
        #expect(snapshot.timeZoneIdentifier == "Europe/Berlin")
        #expect(snapshot.latestPartnerPost != nil)

        let pending = Couple(id: UUID(), userA: me.id, status: .pending, relationshipStart: SampleData.relationshipStart)
        let waiting = SnapshotReducer.snapshot(me: me, couple: pending, partner: nil, latestPartnerPost: SampleData.notePost())
        #expect(waiting.pairing == .waitingForPartner)
        #expect(waiting.latestPartnerPost == nil)
        #expect(waiting.relationshipStart == SampleData.relationshipStart, "counter works while waiting")

        #expect(SnapshotReducer.snapshot(me: me, couple: nil, partner: nil, latestPartnerPost: nil).pairing == .unpaired)
        #expect(SnapshotReducer.snapshot(me: nil, couple: nil, partner: nil, latestPartnerPost: nil) == .empty)
    }

    @Test func pushSetsLatestPostWithThumbnail() {
        let base = SampleData.pairedSnapshot(latestPartnerPost: nil)
        let date = Date(timeIntervalSince1970: 1_000_000)
        let next = SnapshotReducer.applying(postPush(at: date), to: base, thumbnailFileName: "x.jpg")
        #expect(next.latestPartnerPost?.thumbnailFileName == "x.jpg")
        #expect(next.latestPartnerPost?.createdAt == date)
        #expect(next.pairing == .paired)
    }

    @Test func olderPushNeverReplacesNewerPost() {
        let newer = SnapshotReducer.applying(postPush(at: Date(timeIntervalSince1970: 2_000)), to: .empty)
        let afterOld = SnapshotReducer.applying(postPush(at: Date(timeIntervalSince1970: 1_000)), to: newer)
        #expect(afterOld == newer)
    }

    @Test func pushOnEmptySnapshotFillsPartnerName() {
        let next = SnapshotReducer.applying(postPush(at: .now, name: "Elif"), to: .empty)
        #expect(next.partner == Member(id: SampleData.partnerID, displayName: "Elif"))
    }

    @Test func partnerJoinedAndEnded() {
        let joined = SnapshotReducer.applying(.partnerJoined(coupleID: UUID(), partner: partner.member), to: SampleData.waitingSnapshot)
        #expect(joined.pairing == .paired)
        #expect(joined.partner == partner.member)
        #expect(joined.relationshipStart == SampleData.relationshipStart, "keeps the counter")

        let ended = SnapshotReducer.applying(.coupleEnded(coupleID: UUID()), to: SampleData.pairedSnapshot())
        #expect(ended.pairing == .unpaired)
        #expect(ended.partner == nil && ended.latestPartnerPost == nil)
        #expect(ended.me == SampleData.me)
    }

    @Test func mergeKeepsNewerPostFromPushAndKnownThumbnail() {
        let older = PostSummary(id: UUID(), senderID: SampleData.partnerID, kind: .photo, createdAt: Date(timeIntervalSince1970: 1_000))
        var newer = PostSummary(id: UUID(), senderID: SampleData.partnerID, kind: .photo, thumbnailFileName: "new.jpg", createdAt: Date(timeIntervalSince1970: 2_000))
        let fresh = SampleData.pairedSnapshot(latestPartnerPost: older)
        let disk = SampleData.pairedSnapshot(latestPartnerPost: newer)
        #expect(SnapshotReducer.merging(fresh: fresh, onDisk: disk).latestPartnerPost?.id == newer.id)

        // Same post: keep the thumbnail the extension already downloaded.
        newer.thumbnailFileName = nil
        let freshSame = SampleData.pairedSnapshot(latestPartnerPost: newer)
        var diskSame = newer
        diskSame.thumbnailFileName = "cached.jpg"
        #expect(SnapshotReducer.merging(fresh: freshSame, onDisk: SampleData.pairedSnapshot(latestPartnerPost: diskSame)).latestPartnerPost?.thumbnailFileName == "cached.jpg")

        // A post from someone who is no longer the partner is dropped.
        var stranger = newer
        stranger.senderID = UUID()
        #expect(SnapshotReducer.merging(fresh: fresh, onDisk: SampleData.pairedSnapshot(latestPartnerPost: stranger)) == fresh)
    }
}

@Suite struct WidgetPushTokenStoreTests {
    @Test func savesTokenAndSurvivesUnpairing() throws {
        let store = AppGroupStore(rootURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        #expect(store.loadWidgetPushToken() == nil)
        try store.saveWidgetPushToken(Data([0xab, 0x01]))
        #expect(store.loadWidgetPushToken() == "ab01")
        try store.saveSnapshot(SampleData.pairedSnapshot())
        try store.resetForUnpairing(me: SampleData.me)
        #expect(store.loadWidgetPushToken() == "ab01")
        #expect(try store.loadSnapshot()?.pairing == .unpaired)
        #expect(try store.loadSnapshot()?.me == SampleData.me)
    }
}
