import Foundation
import Testing
@testable import YakinKit

@Suite struct LocalDateTests {
    @Test func parsesAndFormatsISOStrings() throws {
        let date = try #require(LocalDate(isoString: "2025-02-14"))
        #expect(date.year == 2025 && date.month == 2 && date.day == 14)
        #expect(date.isoString == "2025-02-14")
        #expect(LocalDate(year: 7, month: 3, day: 9)?.isoString == "0007-03-09")
    }

    @Test(arguments: ["2025-02-30", "2025-13-01", "2025-00-10", "25-02-14", "2025-2-14", "", "abcd-ef-gh", "2025-02-14T00:00"])
    func rejectsInvalidStrings(_ string: String) {
        #expect(LocalDate(isoString: string) == nil)
    }

    @Test func handlesLeapYears() {
        #expect(LocalDate(isoString: "2024-02-29") != nil)
        #expect(LocalDate(isoString: "2025-02-29") == nil)
        #expect(LocalDate(isoString: "2000-02-29") != nil)
        #expect(LocalDate(isoString: "1900-02-29") == nil)
    }

    @Test func dateFromInstantDependsOnTimeZone() throws {
        // 2025-03-01 22:30 UTC is already 2025-03-02 in Istanbul (UTC+3).
        let instant = try #require(ISO8601DateFormatter().date(from: "2025-03-01T22:30:00Z"))
        #expect(LocalDate(instant, in: TimeZone(identifier: "UTC")!).isoString == "2025-03-01")
        #expect(LocalDate(instant, in: TimeZone(identifier: "Europe/Istanbul")!).isoString == "2025-03-02")
        #expect(LocalDate(instant, in: TimeZone(identifier: "America/New_York")!).isoString == "2025-03-01")
    }

    @Test func dayDifferenceIgnoresDST() throws {
        // Berlin switches to summer time on 2025-03-30; the day count must stay whole.
        let a = try #require(LocalDate(isoString: "2025-03-29"))
        let b = try #require(LocalDate(isoString: "2025-03-31"))
        #expect(a.days(until: b) == 2)
        #expect(b.days(until: a) == -2)
        #expect(a.adding(days: 2) == b)
        #expect(LocalDate(isoString: "2024-12-31")!.adding(days: 1).isoString == "2025-01-01")
    }

    @Test func startOfDayIsLocalMidnight() throws {
        let date = try #require(LocalDate(isoString: "2025-06-10"))
        let istanbul = TimeZone(identifier: "Europe/Istanbul")!
        let expected = try #require(ISO8601DateFormatter().date(from: "2025-06-09T21:00:00Z"))
        #expect(date.startOfDay(in: istanbul) == expected)
    }

    @Test func comparesChronologically() {
        let dates = ["2025-01-02", "2024-12-31", "2025-01-01"].compactMap(LocalDate.init(isoString:))
        #expect(dates.sorted().map(\.isoString) == ["2024-12-31", "2025-01-01", "2025-01-02"])
    }

    @Test func codableRoundTripAsString() throws {
        struct Wrapper: Codable, Equatable { var start: LocalDate }
        let json = Data(#"{"start":"2023-10-29"}"#.utf8)
        let decoded = try JSONDecoder().decode(Wrapper.self, from: json)
        #expect(decoded.start == LocalDate(year: 2023, month: 10, day: 29))
        let encoded = try JSONEncoder().encode(decoded)
        #expect(String(decoding: encoded, as: UTF8.self) == #"{"start":"2023-10-29"}"#)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Wrapper.self, from: Data(#"{"start":"2023-02-31"}"#.utf8))
        }
    }
}
