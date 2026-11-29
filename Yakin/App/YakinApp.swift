import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

@main
struct YakinApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appDelegate.environment)
                .environment(appDelegate.environment.session)
                .environment(appDelegate.environment.router)
                .tint(YakinColor.accent)
                .onOpenURL { appDelegate.environment.router.handle($0) }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await appDelegate.environment.didBecomeActive() }
            }
        }
    }
}
