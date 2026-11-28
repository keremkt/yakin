import Foundation

/// A calendar date without a time or a time zone, e.g. a relationship start date.
///
/// Encoded as an ISO 8601 date string (`"2025-02-14"`), which matches Postgres `date` columns.
public struct LocalDate: Hashable, Sendable, Comparable {
    public let year: Int
    public let month: Int
    public let day: Int

    /// Creates a date and returns `nil` if the components do not form a real Gregorian date.
    public init?(year: Int, month: Int, day: Int) {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        guard
            (1...9999).contains(year),
            let date = Self.utcCalendar.date(from: components),
            Self.utcCalendar.dateComponents([.year, .month, .day], from: date) == components
        else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// Parses `yyyy-MM-dd`.
    public init?(isoString: String) {
        let parts = isoString.split(separator: "-", omittingEmptySubsequences: false)
        guard
            parts.count == 3,
            parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
            let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2])
        else { return nil }
        self.init(year: year, month: month, day: day)
    }

    /// The calendar date that `date` falls on in `timeZone`.
    public init(_ date: Date, in timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        // Components from a real Date are always valid.
        self.year = components.year!
        self.month = components.month!
        self.day = components.day!
    }

    public var isoString: String {
        let y = String(year).leftPadded(to: 4)
        let m = String(month).leftPadded(to: 2)
        let d = String(day).leftPadded(to: 2)
        return "\(y)-\(m)-\(d)"
    }

    /// The instant this date starts in `timeZone` (local midnight, or the first valid instant on DST days).
    public func startOfDay(in timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return calendar.startOfDay(for: calendar.date(from: components)!)
    }

    /// Whole calendar days from `self` to `other` (positive when `other` is later). Independent of DST.
    public func days(until other: LocalDate) -> Int {
        let from = utcMidnight
        let to = other.utcMidnight
        return Self.utcCalendar.dateComponents([.day], from: from, to: to).day!
    }

    public func adding(days: Int) -> LocalDate {
        let date = Self.utcCalendar.date(byAdding: .day, value: days, to: utcMidnight)!
        return LocalDate(date, in: .utc)
    }

    public static func < (lhs: LocalDate, rhs: LocalDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    // MARK: - Private

    private var utcMidnight: Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        return Self.utcCalendar.date(from: components)!
    }

    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .utc
        return calendar
    }()
}

extension LocalDate: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        guard let date = LocalDate(isoString: string) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Expected a yyyy-MM-dd date, got \(string)"
            )
        }
        self = date
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(isoString)
    }
}

extension LocalDate: CustomStringConvertible {
    public var description: String { isoString }
}

extension TimeZone {
    static let utc = TimeZone(identifier: "UTC")!
}

private extension String {
    func leftPadded(to length: Int) -> String {
        count >= length ? self : String(repeating: "0", count: length - count) + self
    }
}
