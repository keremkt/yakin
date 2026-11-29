import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Chooses the screen from the session phase and the onboarding progress.
struct RootView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionModel.self) private var session
    @State private var progress = OnboardingProgressStore()
    @State private var celebrationTrigger = 0

    var body: some View {
        @Bindable var session = session
        ZStack {
            content
                .transition(.opacity)
            Celebration(trigger: celebrationTrigger)
                .ignoresSafeArea()
        }
        .animation(.spring(duration: 0.4), value: screenKey)
        .task { await session.refresh() }
        .onChange(of: isPaired) { wasPaired, nowPaired in
            if !wasPaired && nowPaired { celebrationTrigger += 1 }
        }
        .errorAlert($session.errorKey)
    }

    private var isPaired: Bool {
        if case .paired = session.phase { return true }
        return false
    }

    private var onboardingStep: OnboardingStep {
        OnboardingStep.current(phase: session.phase, progress: progress.progress)
    }

    /// Changes whenever the visible screen changes (drives the transition).
    private var screenKey: String {
        switch session.phase {
        case .loading: "loading"
        case .signedOut: "signedOut"
        case .needsProfile: "name"
        case .pairing, .paired: "\(isPaired)-\(onboardingStep)"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch session.phase {
        case .loading:
            LaunchView()
        case .signedOut:
            WelcomeView()
        case .needsProfile:
            NameStepView()
        case .pairing, .paired:
            switch onboardingStep {
            case .pair:
                PairView()
            case .startDate:
                StartDateView(onFinish: { progress.markStartDateHandled() })
            case .notifications:
                NotificationPermissionView(onFinish: { progress.markNotificationsHandled() })
            case .widgetGuide:
                WidgetGuideView(onFinish: { progress.markWidgetGuideHandled() })
            case .done:
                if isPaired { MainTabView() } else { WaitingView() }
            }
        }
    }
}

/// Shown for the first refresh after launch.
private struct LaunchView: View {
    var body: some View {
        ProgressView()
            .controlSize(.large)
            .yakinScreen()
    }
}

#Preview("Signed out") {
    let environment = AppEnvironment.preview(.signedOut)
    RootView().environment(environment).environment(environment.session).environment(environment.router)
}

#Preview("Waiting") {
    let environment = AppEnvironment.preview(.waiting)
    RootView().environment(environment).environment(environment.session).environment(environment.router)
}

#Preview("Paired") {
    let environment = AppEnvironment.preview(.paired)
    RootView().environment(environment).environment(environment.session).environment(environment.router)
}
