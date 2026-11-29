import SwiftUI
import WidgetKit

/// WidgetBundleBuilder has no if/else, and `.pushHandler` needs iOS 26, so the entry point
/// picks one of two bundles at launch (pattern recommended on the Apple Developer Forums).
@main
enum YakinWidgetsEntryPoint {
    static func main() {
        if #available(iOS 26.0, *) {
            YakinWidgetsBundleWithPush.main()
        } else {
            YakinWidgetsBundle.main()
        }
    }
}

struct YakinWidgetsBundle: WidgetBundle {
    var body: some Widget {
        PartnerWidget()
        LockScreenPostWidget()
        LockScreenDaysWidget()
    }
}

/// iOS 26+: the partner widget also receives WidgetKit push updates (CLAUDE.md §4.3 step 5).
@available(iOS 26.0, *)
struct YakinWidgetsBundleWithPush: WidgetBundle {
    var body: some Widget {
        PartnerWidgetWithPush()
        LockScreenPostWidget()
        LockScreenDaysWidget()
    }
}
