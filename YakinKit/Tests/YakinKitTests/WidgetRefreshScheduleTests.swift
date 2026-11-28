import Foundation
import Testing
@testable import YakinKit

@Suite struct WidgetRefreshScheduleTests {
    let istanbul = TimeZone(identifier: "Europe/Istanbul")!
    let now = ISO8601DateFormatter().date(from: "2025-06-10T09:00:00Z")! // 12:00 Istanbul

    @Test func withoutPostOnlyNowAndMidnight() {
        let dates = WidgetRefreshSchedule.entryDates(now: now, postDate: nil, timeZone: istanbul)
        #expect(dates == [now, ISO8601DateFormatter().date(from: "2025-06-10T21:00:00Z")!])
    }

    @Test func freshPostGetsMinuteThenFiveMinuteThenHourlyEntries() {
        let dates = WidgetRefreshSchedule.entryDates(now: now, postDate: now, timeZone: istanbul)
        let offsets = dates.map { Int($0.timeIntervalSince(now) / 60) }
        #expect(Array(offsets.prefix(11)) == [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
        #expect(offsets.contains(15) && offsets.contains(55) && offsets.contains(60))
        #expect(!offsets.contains(11) && !offsets.contains(61))
        #expect(offsets.contains(120))
        // Midnight Istanbul is 9 h after now.
        #expect(offsets.contains(9 * 60))
    }

    @Test func oldPostOnlyHourlyEntries() {
        let postDate = now.addingTimeInterval(-3 * 60 * 60 - 20 * 60) // 3 h 20 min ago
        let dates = WidgetRefreshSchedule.entryDates(now: now, postDate: postDate, timeZone: istanbul)
        let first = dates.dropFirst().first!
        #expect(first.timeIntervalSince(postDate) == 4 * 60 * 60)
    }

    @Test func entriesStaySortedUniqueAndWithinHorizon() {
        let dates = WidgetRefreshSchedule.entryDates(now: now, postDate: now.addingTimeInterval(-30), timeZone: istanbul)
        #expect(dates.first == now)
        #expect(dates == dates.sorted())
        #expect(Set(dates).count == dates.count)
        #expect(dates.last! <= now.addingTimeInterval(WidgetRefreshSchedule.horizon))
        #expect(dates.count < 60, "keep timelines small for the widget memory budget")
    }

    @Test func postInTheFutureDoesNotCrashOrEmitPastEntries() {
        let dates = WidgetRefreshSchedule.entryDates(now: now, postDate: now.addingTimeInterval(120), timeZone: istanbul)
        #expect(dates.allSatisfy { $0 >= now })
    }
}
