import UIKit
import UserNotifications
import YakinKit
import os

/// Push registration and notification handling (CLAUDE.md §4.1 App/).
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let environment = AppEnvironment.live()

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        #if !YAKIN_DEMO
        Task {
            // Permission is asked during onboarding; afterwards refresh the token on every launch.
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            if settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional {
                application.registerForRemoteNotifications()
            }
        }
        #endif
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { await environment.didReceiveAPNsToken(deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error) {
        Logger.app.error("APNs registration failed: \(error.localizedDescription, privacy: .public)")
    }

    /// Silent pushes (`couple_ended`) and pushes delivered while the app is in the background.
    func application(_ application: UIApplication, didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        guard let push = PushPayload(userInfo: userInfo) else { return .noData }
        await environment.session.handle(push)
        return .newData
    }

    // MARK: UNUserNotificationCenterDelegate
    // nonisolated: the payload is decoded where the notification arrives, then handed to the
    // main actor as a Sendable value.

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        if let push = PushPayload(userInfo: notification.request.content.userInfo) {
            await handleInForeground(push)
        }
        return [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let push = PushPayload(userInfo: response.notification.request.content.userInfo) else { return }
        await open(push)
    }

    private func handleInForeground(_ push: PushPayload) async {
        // The app is open: always refresh, the widget is rewritten by the session (CLAUDE.md §4.3).
        await environment.session.handle(push)
    }

    private func open(_ push: PushPayload) async {
        await environment.session.handle(push)
        if case .post(let postPush) = push {
            environment.router.openPost(postPush.post.id)
        }
    }
}
