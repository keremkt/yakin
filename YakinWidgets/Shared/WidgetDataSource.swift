import Foundation
import YakinKit
import os

/// Read-only access to the App Group from the widget extension.
enum WidgetDataSource {
    static let logger = Logger(subsystem: "app.yakin.widgets", category: "data")

    static func makeStore() -> AppGroupStore? {
        do {
            let configuration = try AppConfiguration.current()
            return try AppGroupStore(appGroupIdentifier: configuration.appGroupIdentifier)
        } catch {
            logger.error("App Group unavailable: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    static func loadSnapshot(from store: AppGroupStore?) -> WidgetSnapshot? {
        guard let store else { return nil }
        do {
            return try store.loadSnapshot()
        } catch {
            logger.error("Snapshot unreadable: \(String(describing: error), privacy: .public)")
            return nil
        }
        // Phase 1: fall back to fetching the latest post from the backend when nil.
    }
}
