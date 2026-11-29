import Foundation
import Observation
import YakinFeatures

/// Persists which onboarding steps were completed or skipped on this device.
@MainActor
@Observable
final class OnboardingProgressStore {
    private enum Key {
        static let startDate = "onboarding.startDateHandled"
        static let notifications = "onboarding.notificationsHandled"
        static let widgetGuide = "onboarding.widgetGuideHandled"
    }

    private let defaults: UserDefaults
    private(set) var progress: OnboardingStep.Progress

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        progress = OnboardingStep.Progress(
            startDateHandled: defaults.bool(forKey: Key.startDate),
            notificationsHandled: defaults.bool(forKey: Key.notifications),
            widgetGuideHandled: defaults.bool(forKey: Key.widgetGuide)
        )
    }

    func markStartDateHandled() {
        progress.startDateHandled = true
        defaults.set(true, forKey: Key.startDate)
    }

    func markNotificationsHandled() {
        progress.notificationsHandled = true
        defaults.set(true, forKey: Key.notifications)
    }

    func markWidgetGuideHandled() {
        progress.widgetGuideHandled = true
        defaults.set(true, forKey: Key.widgetGuide)
    }

    /// A different account signs in on this phone: show every step again.
    static func reset(defaults: UserDefaults = .standard) {
        for key in [Key.startDate, Key.notifications, Key.widgetGuide] {
            defaults.removeObject(forKey: key)
        }
    }
}
