import Foundation
import Testing
@testable import YakinKit

@Suite struct DayCounterTests {
    let istanbul = TimeZone(identifier: "Europe/Istanbul")!
    let newYork = TimeZone(identifier: "America/New_York")!

    private func instant(_ iso: String) throws -> Date {
        try #require(ISO8601DateFormatter().date(from: iso))
    }

    @Test func startDayIsDayZero() throws {
        let start = try #require(LocalDate(isoString: "2025-05-01"))
        #expect(DayCounter.daysTogether(since: start, at: try instant("2025-05-01T09:00:00Z"), in: istanbul) == 0)
        #expect(DayCounter.daysTogether(since: start, at: try instant("2025-05-02T09:00:00Z"), in: istanbul) == 1)
        #expect(DayCounter.daysTogether(since: start, at: try instant("2026-05-01T09:00:00Z"), in: istanbul) == 365)
    }

    @Test func countFlipsAtMidnightInCoupleTimeZone() throws {
        let start = try #require(LocalDate(isoString: "2025-01-01"))
        // 20:59 UTC = 23:59 Istanbul, 21:00 UTC = 00:00 Istanbul next day.
        #expect(DayCounter.daysTogether(since: start, at: try instant("2025-01-10T20:59:59Z"), in: istanbul) == 9)
        #expect(DayCounter.daysTogether(since: start, at: try instant("2025-01-10T21:00:00Z"), in: istanbul) == 10)
    }

    @Test func bothPartnersSeeTheSameNumberRegardlessOfDeviceZone() throws {
        // Same instant; the couple zone (Istanbul) decides, not the viewer's device zone.
        let start = try #require(LocalDate(isoString: "2025-01-01"))
        let now = try instant("2025-01-10T22:00:00Z") // 01:00 in Istanbul, 17:00 in New York
        let snapshot = WidgetSnapshot(pairing: .paired, relationshipStart: start, timeZoneIdentifier: "Europe/Istanbul")
        #expect(snapshot.daysTogether(at: now) == 10)
        #expect(DayCounter.daysTogether(since: start, at: now, in: newYork) == 9)
    }

    @Test func futureStartClampsToZero() throws {
        let start = try #require(LocalDate(isoString: "2030-01-01"))
        #expect(DayCounter.daysTogether(since: start, at: try instant("2025-01-01T12:00:00Z"), in: istanbul) == 0)
    }

    @Test func nextMidnightIsLocal() throws {
        let next = DayCounter.nextMidnight(after: try instant("2025-01-10T20:00:00Z"), in: istanbul)
        #expect(next == (try instant("2025-01-10T21:00:00Z")))
        // Exactly at midnight, the next one is 24 h later.
        let after = DayCounter.nextMidnight(after: next, in: istanbul)
        #expect(after == (try instant("2025-01-11T21:00:00Z")))
    }

    @Test func nextMidnightAcrossDSTChange() throws {
        // New York springs forward on 2025-03-09; that day has 23 hours.
        let next = DayCounter.nextMidnight(after: try instant("2025-03-09T12:00:00Z"), in: newYork)
        #expect(next == (try instant("2025-03-10T04:00:00Z")))
    }
}

@Suite struct DeepLinkTests {
    @Test func roundTrips() {
        let id = UUID()
        #expect(DeepLink.destination(of: DeepLink.post(id)) == .post(id))
        #expect(DeepLink.destination(of: DeepLink.camera) == .camera)
        #expect(DeepLink.destination(of: DeepLink.memories) == .memories)
        #expect(DeepLink.destination(of: URL(string: "https://example.com/post/x")!) == nil)
        #expect(DeepLink.destination(of: URL(string: "yakin://post/not-a-uuid")!) == nil)
    }
}
