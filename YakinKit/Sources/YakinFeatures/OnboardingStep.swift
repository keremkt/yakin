import Foundation
import YakinKit

/// Onboarding after the name step (CLAUDE.md §6.1, steps 4–7).
/// Pairing comes first; the start date, notification permission and widget guide follow,
/// whether the partner has joined yet or not.
public enum OnboardingStep: Equatable, Sendable {
    case pair
    case startDate
    case notifications
    case widgetGuide
    /// Onboarding finished: waiting screen or the main tabs, depending on the phase.
    case done

    public struct Progress: Equatable, Sendable {
        public var startDateHandled: Bool
        public var notificationsHandled: Bool
        public var widgetGuideHandled: Bool

        public init(startDateHandled: Bool = false, notificationsHandled: Bool = false, widgetGuideHandled: Bool = false) {
            self.startDateHandled = startDateHandled
            self.notificationsHandled = notificationsHandled
            self.widgetGuideHandled = widgetGuideHandled
        }
    }

    public static func current(phase: AppPhase, progress: Progress) -> OnboardingStep {
        let couple: Couple
        switch phase {
        case .pairing(_, let pending?): couple = pending
        case .paired(_, let paired, _): couple = paired
        case .pairing(_, nil): return .pair
        default: return .done
        }
        if !progress.startDateHandled && couple.relationshipStart == nil { return .startDate }
        if !progress.notificationsHandled { return .notifications }
        if !progress.widgetGuideHandled { return .widgetGuide }
        return .done
    }
}
