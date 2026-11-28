import UserNotifications
import YakinKit
import os

/// Runs before a `mutable-content: 1` notification is shown.
///
/// Phase 0: a pass-through skeleton so the target, signing and App Group are in place.
/// Phase 1 (CLAUDE.md §4.3, step 4): download the signed thumbnail URL from the payload,
/// write it with `AppGroupStore.saveThumbnail`, update the `WidgetSnapshot`, attach the
/// image to the notification and call `WidgetCenter.shared.reloadTimelines(ofKind:)`.
final class NotificationService: UNNotificationServiceExtension {
    private let logger = Logger(subsystem: "app.yakin.notification-service", category: "nse")
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var bestAttemptContent: UNMutableNotificationContent?

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        self.contentHandler = contentHandler
        let content = (request.content.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
        bestAttemptContent = content

        if (try? AppConfiguration.current()) == nil {
            logger.error("Configuration missing in notification service extension")
        }

        contentHandler(content)
    }

    /// Called just before the system kills the extension (~30 s budget). Deliver whatever we have.
    override func serviceExtensionTimeWillExpire() {
        if let contentHandler, let bestAttemptContent {
            contentHandler(bestAttemptContent)
        }
    }
}
