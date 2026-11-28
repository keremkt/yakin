import Foundation

/// Day arithmetic for counters. All day boundaries are evaluated in the couple's time zone,
/// so both partners see the same number even when they live in different zones.
public enum DayCounter {
    /// Whole calendar days elapsed since `start`, as seen in `timeZone` at `now`.
    ///
    /// The start day itself counts as day 0, the next day as 1, and so on.
    /// A start date in the future yields 0 (the UI never shows negative "together" days).
    public static func daysTogether(since start: LocalDate, at now: Date, in timeZone: TimeZone) -> Int {
        max(0, start.days(until: LocalDate(now, in: timeZone)))
    }

    /// The next local midnight after `now` in `timeZone`. Widgets that show day counts
    /// schedule a timeline entry here so the number flips exactly at midnight.
    public static func nextMidnight(after now: Date, in timeZone: TimeZone) -> Date {
        LocalDate(now, in: timeZone).adding(days: 1).startOfDay(in: timeZone)
    }
}
