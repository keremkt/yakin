import Foundation
import Testing
@testable import YakinKit

@Suite struct WidgetSnapshotTests {
    @Test func roundTripsThroughJSON() throws {
        let snapshot = SampleData.pairedSnapshot(latestPartnerPost: SampleData.photoPost(thumbnailFileName: "abc.jpg"))
        let data = try WidgetSnapshot.makeEncoder().encode(snapshot)
        let decoded = try WidgetSnapshot.makeDecoder().decode(WidgetSnapshot.self, from: data)
        // ISO 8601 drops sub-second precision; compare at second granularity.
        #expect(decoded.pairing == .paired)
        #expect(decoded.partner == SampleData.partner)
        #expect(decoded.relationshipStart == SampleData.relationshipStart)
        #expect(decoded.latestPartnerPost?.thumbnailFileName == "abc.jpg")
        #expect(abs(decoded.generatedAt.timeIntervalSince(snapshot.generatedAt)) < 1)
    }

    @Test func decodesSnapshotWithoutOptionalFields() throws {
        let json = #"{"schemaVersion":1,"generatedAt":"2025-01-01T00:00:00Z","pairing":"unpaired"}"#
        let snapshot = try WidgetSnapshot.makeDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        #expect(snapshot.pairing == .unpaired)
        #expect(snapshot.latestPartnerPost == nil)
        #expect(snapshot.daysTogether(at: .now) == nil)
    }

    @Test func ignoresUnknownFieldsFromNewerMinorVersions() throws {
        let json = #"{"schemaVersion":1,"generatedAt":"2025-01-01T00:00:00Z","pairing":"paired","futureField":42}"#
        let snapshot = try WidgetSnapshot.makeDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        #expect(snapshot.pairing == .paired)
    }

    @Test func wireFormatUsesStableNames() throws {
        let post = PostSummary(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            senderID: SampleData.partnerID,
            kind: .note,
            caption: "selam",
            noteStyle: .sage,
            createdAt: Date(timeIntervalSince1970: 0)
        )
        let json = String(decoding: try WidgetSnapshot.makeEncoder().encode(post), as: UTF8.self)
        #expect(json.contains(#""kind":"note""#))
        #expect(json.contains(#""noteStyle":"sage""#))
        #expect(json.contains(#""createdAt":"1970-01-01T00:00:00Z""#))
    }

    @Test func contentComparisonIgnoresTimestamp() {
        let a = SampleData.pairedSnapshot()
        var b = a
        b.generatedAt = a.generatedAt.addingTimeInterval(60)
        #expect(a != b)
        #expect(a.hasSameContent(as: b))
        b.partner?.displayName = "Ela"
        #expect(!a.hasSameContent(as: b))
        #expect(!a.hasSameContent(as: nil))
    }

    @Test func fallsBackToDeviceTimeZoneForUnknownIdentifier() {
        let snapshot = WidgetSnapshot(pairing: .paired, timeZoneIdentifier: "Mars/Olympus_Mons")
        #expect(snapshot.timeZone == .current)
    }
}
