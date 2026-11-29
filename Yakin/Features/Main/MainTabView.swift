import SwiftUI
import YakinUI

/// Three tabs; the app opens on the camera (CLAUDE.md §6.3). The tab bar becomes Liquid Glass on iOS 26 automatically.
struct MainTabView: View {
    @Environment(DeepLinkRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            Tab("tab.camera", systemImage: "camera.fill", value: AppTab.camera) {
                CameraScreen()
            }
            Tab("tab.memories", systemImage: "square.grid.2x2.fill", value: AppTab.memories) {
                MemoriesView()
            }
            Tab("tab.us", systemImage: "heart.fill", value: AppTab.us) {
                UsView()
            }
        }
    }
}

#Preview {
    let environment = AppEnvironment.preview(.paired)
    MainTabView()
        .environment(environment)
        .environment(environment.session)
        .environment(environment.router)
        .task { await environment.session.refresh() }
}
