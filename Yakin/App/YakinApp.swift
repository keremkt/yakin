import SwiftUI
import YakinKit
import YakinUI

@main
struct YakinApp: App {
    @State private var environment = AppEnvironment.live()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .tint(YakinColor.accent)
        }
    }
}
