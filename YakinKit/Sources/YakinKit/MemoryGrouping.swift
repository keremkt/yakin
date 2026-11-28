import Foundation

/// Groups posts into month sections, newest first (Anılar grid).
public enum MemoryGrouping {
    public struct Section: Identifiable, Equatable, Sendable {
        /// First day of the month, used as the section id and title source.
        public var month: LocalDate
        public var posts: [Post]
        public var id: String { month.isoString }
    }

    public static func sections(_ posts: [Post], in timeZone: TimeZone) -> [Section] {
        let grouped = Dictionary(grouping: posts) { post -> LocalDate in
            let date = LocalDate(post.createdAt, in: timeZone)
            return LocalDate(year: date.year, month: date.month, day: 1)!
        }
        return grouped
            .map { Section(month: $0.key, posts: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.month > $1.month }
    }
}
