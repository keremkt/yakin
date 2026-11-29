import UIKit
import SwiftUI
import UserNotifications
import YakinUI

/// Step 6: explain the value first, then ask (CLAUDE.md §9: push after explaining).
struct NotificationPermissionView: View {
    let onFinish: () -> Void
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.l) {
            StepHeader("onboarding.notifications.title", subtitle: "onboarding.notifications.subtitle")

            Card {
                VStack(alignment: .leading, spacing: YakinSpacing.s) {
                    benefit("photo.on.rectangle", "onboarding.notifications.benefit.widget")
                    benefit("heart.text.square", "onboarding.notifications.benefit.joined")
                    benefit("lock.shield", "onboarding.notifications.benefit.privacy")
                }
            }

            Spacer()

            PrimaryButton("onboarding.notifications.allow", systemImage: "bell.badge", isLoading: isAsking) {
                Task { await ask() }
            }
            Button("common.notNow", action: onFinish)
                .buttonStyle(.yakinSecondary)
        }
        .padding(YakinSpacing.l)
        .yakinScreen()
    }

    private func benefit(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        Label {
            Text(text).font(YakinFont.callout).foregroundStyle(YakinColor.textPrimary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(YakinColor.accent)
        }
    }

    private func ask() async {
        isAsking = true
        defer { isAsking = false }
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        #if !YAKIN_DEMO
        // The demo build has no push entitlement; it uses local notifications only.
        if granted {
            UIApplication.shared.registerForRemoteNotifications()
        }
        #endif
        onFinish()
    }
}

#Preview {
    NotificationPermissionView(onFinish: {})
}
