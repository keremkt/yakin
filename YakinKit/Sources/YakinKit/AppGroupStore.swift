import Foundation

/// File-based storage shared by the app, the widget extension and the notification service
/// extension through the App Group container.
///
/// Layout inside the container:
/// ```
/// Widget/
///   snapshot.json
///   Thumbnails/<post-id>.jpg
/// ```
///
/// Writes are atomic (write to a temp file, then rename), so a reader in another process
/// sees either the old or the new snapshot, never a half-written one.
public struct AppGroupStore: Sendable {
    public enum StoreError: Error, Equatable {
        case appGroupUnavailable(String)
        case invalidFileName(String)
    }

    /// How many unreferenced thumbnails to keep around. A small buffer avoids deleting a
    /// thumbnail another process has just written but not referenced yet.
    public static let spareThumbnailCount = 3

    public let rootURL: URL

    public init(rootURL: URL) {
        self.rootURL = rootURL
    }

    #if canImport(Darwin)
    /// Opens the store in the App Group container. Throws if the App Group entitlement is missing.
    public init(appGroupIdentifier: String) throws {
        guard let url = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupIdentifier
        ) else {
            throw StoreError.appGroupUnavailable(appGroupIdentifier)
        }
        self.init(rootURL: url)
    }
    #endif

    public var widgetDirectory: URL { rootURL.appendingPathComponent("Widget", isDirectory: true) }
    public var snapshotURL: URL { widgetDirectory.appendingPathComponent("snapshot.json") }
    public var thumbnailsDirectory: URL { widgetDirectory.appendingPathComponent("Thumbnails", isDirectory: true) }

    // MARK: - Snapshot

    /// Returns the stored snapshot, or `nil` when none exists or it was written by a newer
    /// app version with an incompatible schema. Throws only for unreadable or corrupt files.
    public func loadSnapshot() throws -> WidgetSnapshot? {
        let data: Data
        do {
            data = try Data(contentsOf: snapshotURL)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
        let snapshot = try WidgetSnapshot.makeDecoder().decode(WidgetSnapshot.self, from: data)
        guard snapshot.schemaVersion <= WidgetSnapshot.currentSchemaVersion else { return nil }
        return snapshot
    }

    /// Writes the snapshot atomically and removes thumbnails it no longer references.
    public func saveSnapshot(_ snapshot: WidgetSnapshot) throws {
        try ensureDirectory(widgetDirectory)
        let data = try WidgetSnapshot.makeEncoder().encode(snapshot)
        try data.write(to: snapshotURL, options: Self.writeOptions)
        try pruneThumbnails(keeping: snapshot.latestPartnerPost?.thumbnailFileName)
    }

    /// Reads, transforms and writes the snapshot. Starts from `.empty` when none exists.
    @discardableResult
    public func updateSnapshot(_ transform: (inout WidgetSnapshot) -> Void) throws -> WidgetSnapshot {
        var snapshot = (try? loadSnapshot()) ?? .empty
        transform(&snapshot)
        try saveSnapshot(snapshot)
        return snapshot
    }

    // MARK: - Thumbnails

    /// Stores a widget thumbnail for a post and returns the file name to put in the snapshot.
    /// The data must already be downscaled (long edge ~1000 px, < ~200 KB).
    @discardableResult
    public func saveThumbnail(_ data: Data, postID: UUID, fileExtension: String = "jpg") throws -> String {
        let fileName = "\(postID.uuidString.lowercased()).\(fileExtension)"
        try ensureDirectory(thumbnailsDirectory)
        try data.write(to: try thumbnailURL(fileName: fileName), options: Self.writeOptions)
        return fileName
    }

    /// The on-disk URL of a thumbnail. Rejects names that could escape the thumbnail directory.
    public func thumbnailURL(fileName: String) throws -> URL {
        guard Self.isSafeFileName(fileName) else { throw StoreError.invalidFileName(fileName) }
        return thumbnailsDirectory.appendingPathComponent(fileName, isDirectory: false)
    }

    /// The thumbnail URL if the file exists.
    public func existingThumbnailURL(fileName: String) -> URL? {
        guard let url = try? thumbnailURL(fileName: fileName),
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    /// Deletes thumbnails except `referenced` and the newest few spares.
    public func pruneThumbnails(keeping referenced: String?) throws {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: thumbnailsDirectory.path) else { return }
        let files = try fileManager.contentsOfDirectory(
            at: thumbnailsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        )
        let newestFirst = files
            .filter { $0.lastPathComponent != referenced }
            .sorted { modificationDate($0) > modificationDate($1) }
        for url in newestFirst.dropFirst(Self.spareThumbnailCount) {
            try? fileManager.removeItem(at: url)
        }
    }

    // MARK: - Widget push token (iOS 26+)

    /// The WidgetKit push token arrives in the widget extension, which has no backend session.
    /// It is parked here and the app registers it with the next device registration.
    public var widgetPushTokenURL: URL { widgetDirectory.appendingPathComponent("widget-push-token") }

    public func saveWidgetPushToken(_ token: Data) throws {
        try ensureDirectory(widgetDirectory)
        try Data(token.hexString.utf8).write(to: widgetPushTokenURL, options: Self.writeOptions)
    }

    /// Hex-encoded token, or nil when none was received yet.
    public func loadWidgetPushToken() -> String? {
        guard let data = try? Data(contentsOf: widgetPushTokenURL) else { return nil }
        let token = String(decoding: data, as: UTF8.self)
        return token.isEmpty ? nil : token
    }

    // MARK: - Reset

    /// Removes all widget data (sign-out, account deletion). The widget push token is kept
    /// only by `resetForUnpairing()`, since it belongs to the device, not the account.
    public func removeAll() throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: widgetDirectory.path) {
            try fileManager.removeItem(at: widgetDirectory)
        }
    }

    /// Ending the pairing: back to the neutral state, keeping the device's widget push token.
    public func resetForUnpairing(me: Member?) throws {
        let token = loadWidgetPushToken()
        try removeAll()
        try saveSnapshot(WidgetSnapshot(pairing: .unpaired, me: me))
        if let token, let data = Data(hexString: token) { try saveWidgetPushToken(data) }
    }

    // MARK: - Private

    private func ensureDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private func modificationDate(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty
            && name.count <= 128
            && !name.hasPrefix(".")
            && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" || $0 == ".") }
    }

    /// Lock screen widgets render while the device is locked, so files must stay readable
    /// after the first unlock following a reboot.
    private static var writeOptions: Data.WritingOptions {
        #if os(iOS)
        [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        [.atomic]
        #endif
    }
}
