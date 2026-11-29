import Foundation
import WidgetKit
import YakinKit

/// Receives the WidgetKit push token (iOS 26+). The widget extension has no backend session,
/// so the token is parked in the App Group and the app registers it with `register_device`.
@available(iOS 26.0, *)
struct YakinWidgetPushHandler: WidgetPushHandler {
    func pushTokenDidChange(_ pushInfo: WidgetPushInfo, widgets: [WidgetInfo]) {
        guard let store = WidgetDataSource.makeStore() else { return }
        do {
            try store.saveWidgetPushToken(pushInfo.token)
        } catch {
            WidgetDataSource.logger.error("Saving widget push token failed: \(String(describing: error), privacy: .public)")
        }
    }
}
