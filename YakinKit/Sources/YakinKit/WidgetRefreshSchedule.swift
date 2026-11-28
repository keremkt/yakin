import Foundation

/// When a widget showing "2 dk önce" style text needs a fresh timeline entry.
///
/// Relative text is rendered ahead of time by WidgetKit, so instead of a ticking timer we
/// emit entries at the moments the label changes: every minute for the first 10 minutes,
/// every 5 minutes until an hour, then hourly. Day counters also change at local midnight.
public enum WidgetRefreshSchedule {
    /// How far ahead a single timeline reaches. WidgetKit asks again at the end.
    public static let horizon: TimeInterval = 24 * 60 * 60

    /// Entry dates in `[now, now + horizon]`, sorted and starting with `now`.
    ///
    /// - Parameters:
    ///   - postDate: when the displayed post was created, or `nil` when no relative time is shown.
    ///   - timeZone: the couple's time zone, for the midnight entry.
    public static func entryDates(now: Date, postDate: Date?, timeZone: TimeZone) -> [Date] {
        let end = now.addingTimeInterval(horizon)
        var dates: Set<Date> = [now, DayCounter.nextMidnight(after: now, in: timeZone)]

        if let postDate {
            var offset: TimeInterval = 0
            while true {
                offset += step(forAge: offset)
                let date = postDate.addingTimeInterval(offset)
                if date > end { break }
                if date > now { dates.insert(date) }
            }
        }
        return dates.filter { $0 <= end }.sorted()
    }

    /// Spacing between label changes for a post of the given age.
    static func step(forAge age: TimeInterval) -> TimeInterval {
        switch age {
        case ..<(10 * 60): 60
        case ..<(60 * 60): 5 * 60
        default: 60 * 60
        }
    }
}
