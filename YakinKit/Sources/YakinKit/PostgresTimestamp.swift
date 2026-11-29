import Foundation

/// Parses the timestamp formats PostgREST and Postgres emit for `timestamptz`, e.g.
/// `2026-11-28T21:15:30.123456+00:00`, `2026-11-28T21:15:30Z`, `2026-11-28 21:15:30+03`.
///
/// `ISO8601DateFormatter` does not reliably accept six fractional digits or `+03` offsets,
/// and it is not `Sendable`, so the parsing is done by hand.
public enum PostgresTimestamp {
    public static func parse(_ string: String) -> Date? {
        let chars = Array(string.utf8)
        var index = 0

        func number(_ count: Int) -> Int? {
            guard index + count <= chars.count else { return nil }
            var value = 0
            for offset in 0..<count {
                let c = chars[index + offset]
                guard c >= 48, c <= 57 else { return nil }
                value = value * 10 + Int(c - 48)
            }
            index += count
            return value
        }
        func expect(_ options: [UInt8]) -> Bool {
            guard index < chars.count, options.contains(chars[index]) else { return false }
            index += 1
            return true
        }

        guard
            let year = number(4), expect([45]),        // -
            let month = number(2), expect([45]),
            let day = number(2), expect([84, 116, 32]), // T t space
            let hour = number(2), expect([58]),         // :
            let minute = number(2), expect([58]),
            let second = number(2)
        else { return nil }

        var fraction: Double = 0
        if index < chars.count, chars[index] == 46 { // .
            index += 1
            var scale = 0.1
            var digits = 0
            while index < chars.count, chars[index] >= 48, chars[index] <= 57 {
                fraction += Double(chars[index] - 48) * scale
                scale /= 10
                index += 1
                digits += 1
            }
            guard digits > 0 else { return nil }
        }

        var offsetSeconds = 0
        if index < chars.count {
            switch chars[index] {
            case 90, 122: // Z z
                index += 1
            case 43, 45: // + -
                let sign = chars[index] == 43 ? 1 : -1
                index += 1
                guard let hours = number(2) else { return nil }
                var minutes = 0
                if index < chars.count {
                    _ = expect([58])
                    guard let m = number(2) else { return nil }
                    minutes = m
                }
                offsetSeconds = sign * (hours * 3600 + minutes * 60)
            default:
                return nil
            }
        }
        guard index == chars.count else { return nil }

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = second
        guard
            (1...12).contains(month), (1...31).contains(day), hour < 24, minute < 60, second < 61,
            let base = utcCalendar.date(from: components)
        else { return nil }
        return base.addingTimeInterval(fraction - Double(offsetSeconds))
    }

    /// Formats with microsecond precision in UTC, e.g. `2026-11-28T21:15:30.123456Z`.
    ///
    /// Postgres stores microseconds; ISO8601DateFormatter (used by supabase-swift for filter
    /// values) keeps only milliseconds and can round a cursor *up*, so `created_at < cursor`
    /// would return the cursor row again (duplicate items when paging).
    public static func string(from date: Date) -> String {
        let totalMicros = (date.timeIntervalSince1970 * 1_000_000).rounded()
        var seconds = (totalMicros / 1_000_000).rounded(.down)
        var micros = Int(totalMicros - seconds * 1_000_000)
        if micros >= 1_000_000 {
            seconds += 1
            micros -= 1_000_000
        }
        let components = utcCalendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: Date(timeIntervalSince1970: seconds))
        func pad(_ value: Int?, _ width: Int) -> String {
            let string = String(value ?? 0)
            return String(repeating: "0", count: max(0, width - string.count)) + string
        }
        return "\(pad(components.year, 4))-\(pad(components.month, 2))-\(pad(components.day, 2))T"
            + "\(pad(components.hour, 2)):\(pad(components.minute, 2)):\(pad(components.second, 2))."
            + "\(pad(micros, 6))Z"
    }

    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()
}

extension JSONDecoder {
    /// Decoder for Supabase responses: snake_case keys are mapped explicitly by each model,
    /// dates accept every Postgres timestamp format.
    public static func yakinBackend() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            guard let date = PostgresTimestamp.parse(string) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognized timestamp \(string)")
            }
            return date
        }
        return decoder
    }
}
