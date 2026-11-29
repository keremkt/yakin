import Foundation
import UserNotifications
import WidgetKit
import YakinKit
import os

/// Runs before a `mutable-content: 1` notification is shown (CLAUDE.md §4.3 step 4):
/// downloads the widget thumbnail from the signed URL in the payload, writes it and the new
/// `WidgetSnapshot` to the App Group, reloads the widgets and attaches the image.
///
/// Budget: ~30 s and ~24 MB. The thumbnail is small (< 200 KB) and never decoded here.
final class NotificationService: UNNotificationServiceExtension, @unchecked Sendable {
    private let logger = Logger(subsystem: "app.yakin.notification-service", category: "nse")
    private let lock = NSLock()
    // Guarded by `lock`: the work task and serviceExtensionTimeWillExpire race to deliver.
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttemptContent: UNMutableNotificationContent?
    private var work: Task<Void, Never>?

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        let content = (request.content.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
        lock.withLock {
            self.contentHandler = contentHandler
            self.bestAttemptContent = content
        }

        guard let push = PushPayload(userInfo: request.content.userInfo) else {
            deliver()
            return
        }

        work = Task { [self] in
            await process(push)
            deliver()
        }
    }

    override func serviceExtensionTimeWillExpire() {
        work?.cancel()
        deliver()
    }

    // MARK: - Work

    private func process(_ push: PushPayload) async {
        guard let store = Self.makeStore() else { return }

        var thumbnailFileName: String?
        var attachmentData: Data?
        if case .post(let postPush) = push, let url = postPush.thumbnailURL, !postPush.post.isSurprise {
            if let data = await download(url) {
                thumbnailFileName = try? store.saveThumbnail(data, postID: postPush.post.id)
                if postPush.preview { attachmentData = data }
            }
        }

        do {
            try store.updateSnapshot { snapshot in
                snapshot = SnapshotReducer.applying(push, to: snapshot, thumbnailFileName: thumbnailFileName)
            }
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            logger.error("Snapshot update failed: \(String(describing: error), privacy: .public)")
        }

        if let attachmentData, let attachment = Self.attachment(for: attachmentData) {
            lock.withLock { bestAttemptContent?.attachments = [attachment] }
        }
    }

    private func download(_ url: URL) async -> Data? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 2_000_000 else { return nil }
            return data
        } catch {
            logger.error("Thumbnail download failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Hands the content to the system exactly once.
    private func deliver() {
        let (handler, content): (((UNNotificationContent) -> Void)?, UNMutableNotificationContent?) = lock.withLock {
            defer {
                contentHandler = nil
                bestAttemptContent = nil
            }
            return (contentHandler, bestAttemptContent)
        }
        if let handler, let content { handler(content) }
    }

    // MARK: - Helpers

    private static func makeStore() -> AppGroupStore? {
        guard let configuration = try? AppConfiguration.current() else { return nil }
        return try? AppGroupStore(appGroupIdentifier: configuration.appGroupIdentifier)
    }

    /// Attachments must be files with an extension; the system moves the file.
    private static func attachment(for data: Data) -> UNNotificationAttachment? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).jpg")
        do {
            try data.write(to: url)
            return try UNNotificationAttachment(identifier: "thumbnail", url: url)
        } catch {
            return nil
        }
    }
}
