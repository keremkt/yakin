import Foundation
import Observation
import YakinKit

/// Anılar: all posts by month with thumbnails from short-lived signed URLs.
@MainActor
@Observable
public final class MemoriesModel {
    public private(set) var posts: [Post] = []
    public private(set) var thumbnailURLs: [String: URL] = [:]
    public private(set) var isLoading = false
    public private(set) var reachedEnd = false
    public var errorKey: String?

    public static let pageSize = 60
    /// Signed URLs live one hour; the grid refreshes them on every load.
    public static let urlLifetime = 3600

    private let session: SessionModel

    public init(session: SessionModel) {
        self.session = session
    }

    public func sections(timeZone: TimeZone) -> [MemoryGrouping.Section] {
        MemoryGrouping.sections(posts, in: timeZone)
    }

    public func reload() async {
        posts = []
        reachedEnd = false
        thumbnailURLs = [:]
        await loadMore()
    }

    public func loadMore() async {
        guard !isLoading, !reachedEnd, let couple = session.couple, couple.status == .active else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let page = try await session.backend.fetchPosts(coupleID: couple.id, before: posts.last?.createdAt, limit: Self.pageSize)
            posts.append(contentsOf: page)
            reachedEnd = page.count < Self.pageSize
            let paths = page.compactMap(\.thumbPath)
            if !paths.isEmpty {
                let urls = try await session.backend.signedURLs(for: paths, expiresIn: Self.urlLifetime)
                thumbnailURLs.merge(urls) { _, new in new }
            }
            errorKey = nil
        } catch {
            errorKey = "error.network"
        }
    }

    public func fullImageURL(for post: Post) async -> URL? {
        guard let path = post.mediaPath else { return nil }
        return try? await session.backend.signedURLs(for: [path], expiresIn: Self.urlLifetime)[path]
    }

    /// "Anıları indir": downloads every full image (oldest first) for saving to Photos.
    public func downloadAllImages(progress: @MainActor (Int, Int) -> Void) async throws -> [Data] {
        guard let couple = session.couple else { return [] }
        var all: [Post] = []
        var before: Date?
        while true {
            let page = try await session.backend.fetchPosts(coupleID: couple.id, before: before, limit: 200)
            all.append(contentsOf: page)
            guard page.count == 200, let last = page.last else { break }
            before = last.createdAt
        }
        let paths = all.reversed().compactMap(\.mediaPath)
        var images: [Data] = []
        for (index, path) in paths.enumerated() {
            images.append(try await session.backend.downloadImage(path: path))
            progress(index + 1, paths.count)
        }
        return images
    }
}
