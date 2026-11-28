// swift-tools-version: 6.0
import PackageDescription

// Shared code for the app, the widget extension and the notification service extension.
// - YakinKit: Foundation-only core (models, App Group storage, date logic). Builds and tests on Linux too.
// - YakinUI: SwiftUI design tokens and small views that both the app and the widgets render.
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
    ],
    targets: [
        .target(name: "YakinKit"),
        .target(name: "YakinUI", dependencies: ["YakinKit"]),
        .testTarget(
            name: "YakinKitTests",
            dependencies: ["YakinKit"],
            // Push payloads shared with supabase/functions/tests (contract tests).
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
