import Foundation
import Observation
import YakinKit
import os

/// App-wide dependencies created once at launch and passed down through the SwiftUI environment.
@MainActor
@Observable
final class AppEnvironment {
    let configuration: AppConfiguration?
    let store: AppGroupStore?
    /// Human-readable setup problem (missing entitlement, bad xcconfig). Shown on the debug screens.
    let setupProblem: String?

    init(configuration: AppConfiguration?, store: AppGroupStore?, setupProblem: String?) {
        self.configuration = configuration
        self.store = store
        self.setupProblem = setupProblem
    }

    static func live(bundle: Bundle = .main) -> AppEnvironment {
        do {
            let configuration = try AppConfiguration.current(bundle: bundle)
            let store = try AppGroupStore(appGroupIdentifier: configuration.appGroupIdentifier)
            return AppEnvironment(configuration: configuration, store: store, setupProblem: nil)
        } catch {
            Logger.app.error("Setup failed: \(String(describing: error), privacy: .public)")
            return AppEnvironment(configuration: nil, store: nil, setupProblem: String(describing: error))
        }
    }

    /// For previews: a store in a temporary directory.
    static func preview() -> AppEnvironment {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("YakinPreview", isDirectory: true)
        return AppEnvironment(configuration: nil, store: AppGroupStore(rootURL: root), setupProblem: nil)
    }
}

extension Logger {
    static let app = Logger(subsystem: "app.yakin", category: "app")
}
