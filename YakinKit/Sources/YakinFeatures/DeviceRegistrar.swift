import Foundation
import YakinKit

/// Sends the APNs token (and the iOS 26 widget push token parked by the widget extension)
/// to the backend. Skips identical re-registrations.
@MainActor
public final class DeviceRegistrar {
    private let backend: any BackendClient
    private let widgets: any WidgetSyncing
    private var lastRegistered: DeviceRegistration?
    public private(set) var apnsToken: String?

    public init(backend: any BackendClient, widgets: any WidgetSyncing) {
        self.backend = backend
        self.widgets = widgets
    }

    public func didReceiveAPNsToken(_ token: Data, environment: APNsEnvironment, appVersion: String?, locale: String?) async {
        apnsToken = token.hexString
        await registerIfNeeded(environment: environment, appVersion: appVersion, locale: locale)
    }

    /// Call on launch / foreground and after sign-in: picks up a new widget push token.
    public func registerIfNeeded(environment: APNsEnvironment, appVersion: String?, locale: String?) async {
        guard let apnsToken, await backend.currentUserID() != nil else { return }
        let registration = DeviceRegistration(
            apnsToken: apnsToken,
            environment: environment,
            widgetPushToken: widgets.widgetPushToken(),
            appVersion: appVersion,
            locale: locale
        )
        guard registration != lastRegistered else { return }
        do {
            try await backend.registerDevice(registration)
            lastRegistered = registration
        } catch {
            // Retried on the next foreground.
        }
    }

    /// After sign-out the next account must register again.
    public func forget() {
        lastRegistered = nil
    }
}
