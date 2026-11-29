import SwiftUI
import WidgetKit
import YakinUI

/// Step 7: three animated steps; detects the widget once it is on the Home or Lock Screen.
struct WidgetGuideView: View {
    let onFinish: () -> Void
    @State private var highlightedStep = 0
    @State private var isInstalled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let steps: [(symbol: String, text: LocalizedStringKey)] = [
        ("hand.tap", "onboarding.widget.step1"),
        ("plus.circle", "onboarding.widget.step2"),
        ("heart.text.square", "onboarding.widget.step3"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.l) {
            StepHeader("onboarding.widget.title", subtitle: "onboarding.widget.subtitle")

            VStack(spacing: YakinSpacing.s) {
                ForEach(steps.indices, id: \.self) { index in
                    HStack(spacing: YakinSpacing.m) {
                        Text(index + 1, format: .number)
                            .font(YakinFont.counter(.headline))
                            .frame(width: 36, height: 36)
                            .background(index == highlightedStep ? YakinColor.accent : YakinColor.surfaceRaised, in: .circle)
                            .foregroundStyle(index == highlightedStep ? YakinColor.onAccent : YakinColor.textPrimary)
                        Text(steps[index].text)
                            .font(YakinFont.callout)
                            .foregroundStyle(YakinColor.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: steps[index].symbol)
                            .foregroundStyle(YakinColor.textSecondary)
                            .symbolEffect(.bounce, value: highlightedStep == index)
                    }
                    .padding(YakinSpacing.s)
                    .background(YakinColor.surface, in: .rect(cornerRadius: YakinRadius.small, style: .continuous))
                }
            }

            if isInstalled {
                Label("onboarding.widget.detected", systemImage: "checkmark.circle.fill")
                    .font(YakinFont.headline)
                    .foregroundStyle(YakinColor.success)
                    .transition(.scale.combined(with: .opacity))
            }

            Spacer()

            PrimaryButton(isInstalled ? "common.done" : "onboarding.widget.later", action: onFinish)
        }
        .padding(YakinSpacing.l)
        .yakinScreen()
        .sensoryFeedback(.success, trigger: isInstalled)
        .task { await cycleSteps() }
        .task { await watchForWidget() }
    }

    private func cycleSteps() async {
        guard !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.spring(duration: 0.4)) { highlightedStep = (highlightedStep + 1) % steps.count }
        }
    }

    /// The user leaves the app to add the widget; check whenever we are visible.
    private func watchForWidget() async {
        while !Task.isCancelled && !isInstalled {
            if await InstalledWidgets.hasPartnerWidget() {
                withAnimation(.spring(duration: 0.5, bounce: 0.4)) { isInstalled = true }
                return
            }
            try? await Task.sleep(for: .seconds(2))
        }
    }
}

#Preview {
    WidgetGuideView(onFinish: {})
}
