import Foundation
import YakinKit

/// Writes widget data and asks WidgetKit to reload. The app implements it with
/// `AppGroupStore` and `WidgetCenter`; tests use `RecordingWidgetSync`.
@MainActor
public protocol WidgetSyncing: AnyObject {
    func loadSnapshot() -> WidgetSnapshot?
    func save(_ snapshot: WidgetSnapshot)
    func saveThumbnail(_ jpeg: Data, postID: UUID) -> String?
    func resetForUnpairing(me: Member?)
    func removeAll()
    func widgetPushToken() -> String?
    func reloadWidgets()
}

/// Prepares a picked or captured image for upload: full size and widget thumbnail JPEGs.
public protocol ImageProcessing: Sendable {
    func prepare(_ imageData: Data) async throws -> PreparedImage
}

public struct PreparedImage: Sendable, Equatable {
    public var full: Data
    public var thumbnail: Data

    public init(full: Data, thumbnail: Data) {
        self.full = full
        self.thumbnail = thumbnail
    }
}

/// In-memory `WidgetSyncing` for tests and previews.
@MainActor
public final class RecordingWidgetSync: WidgetSyncing {
    public private(set) var snapshot: WidgetSnapshot?
    public private(set) var thumbnails: [String: Data] = [:]
    public private(set) var reloadCount = 0
    public var pushToken: String?

    public init(snapshot: WidgetSnapshot? = nil) {
        self.snapshot = snapshot
    }

    public func loadSnapshot() -> WidgetSnapshot? { snapshot }
    public func save(_ snapshot: WidgetSnapshot) { self.snapshot = snapshot }

    public func saveThumbnail(_ jpeg: Data, postID: UUID) -> String? {
        let name = "\(postID.uuidString.lowercased()).jpg"
        thumbnails[name] = jpeg
        return name
    }

    public func resetForUnpairing(me: Member?) {
        snapshot = WidgetSnapshot(pairing: .unpaired, me: me)
        thumbnails.removeAll()
    }

    public func removeAll() {
        snapshot = nil
        thumbnails.removeAll()
    }

    public func widgetPushToken() -> String? { pushToken }
    public func reloadWidgets() { reloadCount += 1 }
}

/// Passes data through unchanged (tests, previews).
public struct PassthroughImageProcessor: ImageProcessing {
    public init() {}
    public func prepare(_ imageData: Data) async throws -> PreparedImage {
        PreparedImage(full: imageData, thumbnail: imageData)
    }
}
