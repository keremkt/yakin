import Foundation
import WidgetKit
import YakinFeatures
import YakinKit
import os

/// `WidgetSyncing` backed by the App Group store and WidgetCenter.
@MainActor
final class AppGroupWidgetSync: WidgetSyncing {
    private let store: AppGroupStore
    private let logger = Logger(subsystem: "app.yakin", category: "widget-sync")

    init(store: AppGroupStore) {
        self.store = store
    }

    func loadSnapshot() -> WidgetSnapshot? {
        try? store.loadSnapshot()
    }

    func save(_ snapshot: WidgetSnapshot) {
        do {
            try store.saveSnapshot(snapshot)
        } catch {
            logger.error("Saving snapshot failed: \(String(describing: error), privacy: .public)")
        }
    }

    func saveThumbnail(_ jpeg: Data, postID: UUID) -> String? {
        try? store.saveThumbnail(jpeg, postID: postID)
    }

    func resetForUnpairing(me: Member?) {
        try? store.resetForUnpairing(me: me)
    }

    func removeAll() {
        try? store.removeAll()
    }

    func widgetPushToken() -> String? {
        store.loadWidgetPushToken()
    }

    func reloadWidgets() {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
