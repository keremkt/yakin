// swift-tools-version: 6.0
import PackageDescription

// Shared code for the app, the widget extension and the notification service extension.
// - YakinKit: Foundation-only core (models, App Group storage, date logic, push payloads).
//   Linked by every target, so it stays small and dependency-free. Builds and tests on Linux.
// - YakinUI: SwiftUI design tokens and small views that both the app and the widgets render.
// - YakinFeatures: app view models (Observation, no SwiftUI) and the in-memory backend.
// - YakinAPI: the Supabase-backed BackendClient. App only; never linked into extensions.
let package = Package(
    name: "YakinKit",
    defaultLocalization: "tr",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
    ],
    products: [
        .library(name: "YakinKit", targets: ["YakinKit"]),
        .library(name: "YakinUI", targets: ["YakinUI"]),
        .library(name: "YakinFeatures", targets: ["YakinFeatures"]),
        .library(name: "YakinAPI", targets: ["YakinAPI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/supabase/supabase-swift.git", from: "2.55.0"),
    ],
    targets: [
        .target(name: "YakinKit"),
        .target(name: "YakinUI", dependencies: ["YakinKit"]),
        .target(name: "YakinFeatures", dependencies: ["YakinKit"]),
        .target(
            name: "YakinAPI",
            dependencies: [
                "YakinKit",
                .product(name: "Supabase", package: "supabase-swift"),
            ]
        ),
        .testTarget(
            name: "YakinKitTests",
            dependencies: ["YakinKit"],
            // Push payloads shared with supabase/functions/tests (contract tests).
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "YakinFeaturesTests", dependencies: ["YakinFeatures", "YakinKit"]),
        // Runs against a local Supabase stack only when YAKIN_INTEGRATION_URL is set.
        .testTarget(name: "YakinAPITests", dependencies: ["YakinAPI", "YakinKit"]),
    ],
    swiftLanguageModes: [.v6]
)
