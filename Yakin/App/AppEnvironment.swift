import Foundation
import Observation
import UIKit
import YakinAPI
import YakinFeatures
import YakinKit
import os

/// App-wide dependencies, created once at launch by `AppDelegate`.
@MainActor
@Observable
final class AppEnvironment {
    let configuration: AppConfiguration?
    let store: AppGroupStore?
    /// Setup problem shown on the developer screen (missing entitlement, bad xcconfig).
    let setupProblem: String?
    /// No Supabase keys in Config.xcconfig: the app runs on the in-memory backend.
    let isDemo: Bool
    let session: SessionModel
    let registrar: DeviceRegistrar
    let imageProcessor: any ImageProcessing
    let router = DeepLinkRouter()

    init(
        configuration: AppConfiguration?,
        store: AppGroupStore?,
        setupProblem: String?,
        backend: any BackendClient,
        widgets: any WidgetSyncing,
        isDemo: Bool,
        imageProcessor: any ImageProcessing = ImageProcessor()
    ) {
        self.configuration = configuration
        self.store = store
        self.setupProblem = setupProblem
        self.isDemo = isDemo
        self.imageProcessor = imageProcessor
        session = SessionModel(backend: backend, widgets: widgets)
        registrar = DeviceRegistrar(backend: backend, widgets: widgets)
    }

    static func live(bundle: Bundle = .main) -> AppEnvironment {
        var problems: [String] = []
        let configuration: AppConfiguration?
        do {
            configuration = try AppConfiguration.current(bundle: bundle)
        } catch {
            configuration = nil
            problems.append(String(describing: error))
        }

        var store: AppGroupStore?
        if let configuration {
            do {
                store = try AppGroupStore(appGroupIdentifier: configuration.appGroupIdentifier)
            } catch {
                problems.append(String(describing: error))
            }
        }
        let widgets: any WidgetSyncing = store.map { AppGroupWidgetSync(store: $0) } ?? RecordingWidgetSync()

        var backend: any BackendClient = InMemoryBackend()
        var isDemo = true
        #if YAKIN_DEMO
        let backendAllowed = false // Demo build: always the in-memory backend.
        #else
        let backendAllowed = true
        #endif
        if backendAllowed, let configuration, configuration.isBackendConfigured {
            do {
                backend = try LiveBackend(configuration: configuration)
                isDemo = false
            } catch {
                problems.append(String(describing: error))
            }
        }

        if !problems.isEmpty {
            Logger.app.error("Setup problems: \(problems.joined(separator: "; "), privacy: .public)")
        }
        return AppEnvironment(
            configuration: configuration,
            store: store,
            setupProblem: problems.isEmpty ? nil : problems.joined(separator: "\n"),
            backend: backend,
            widgets: widgets,
            isDemo: isDemo
        )
    }

    /// APNs environment of this build: development-signed builds use the sandbox.
    var apnsEnvironment: APNsEnvironment {
        #if DEBUG
        .sandbox
        #else
        .production
        #endif
    }

    var appVersion: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    var languageCode: String {
        Locale.current.language.languageCode?.identifier == "en" ? "en" : "tr"
    }

    /// Foreground: reload state, pick up a new widget push token, refresh widgets.
    func didBecomeActive() async {
        await session.refresh()
        await registrar.registerIfNeeded(environment: apnsEnvironment, appVersion: appVersion, locale: languageCode)
    }

    func didReceiveAPNsToken(_ token: Data) async {
        await registrar.didReceiveAPNsToken(token, environment: apnsEnvironment, appVersion: appVersion, locale: languageCode)
    }

    /// For previews: in-memory backend seeded with a scenario.
    static func preview(_ scenario: PreviewScenario = .paired) -> AppEnvironment {
        let environment = AppEnvironment(
            configuration: nil,
            store: nil,
            setupProblem: nil,
            backend: scenario.backend(),
            widgets: RecordingWidgetSync(),
            isDemo: true,
            imageProcessor: PassthroughImageProcessor()
        )
        return environment
    }
}

extension Logger {
    static let app = Logger(subsystem: "app.yakin", category: "app")
}
