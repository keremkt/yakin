import WidgetKit
import YakinKit

/// Which of our widgets the user placed (onboarding guide, analytics later).
enum InstalledWidgets {
    struct Widget: Hashable, Sendable {
        var kind: String
        var family: String
    }

    // nonisolated: the completion handler may run off the main thread.
    nonisolated static func current() async -> [Widget] {
        await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                let widgets = (try? result.get())?.map { Widget(kind: $0.kind, family: "\($0.family)") } ?? []
                continuation.resume(returning: widgets)
            }
        }
    }

    static func hasPartnerWidget() async -> Bool {
        await current().contains { $0.kind == WidgetKind.partner || $0.kind == WidgetKind.lockScreenPost || $0.kind == WidgetKind.lockScreenDays }
    }
}
