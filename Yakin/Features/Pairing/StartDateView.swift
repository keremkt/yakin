import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Step 5: "Ne zamandan beri birliktesiniz?" with a live "Birlikte 487 gün" (first aha moment).
struct StartDateView: View {
    @Environment(SessionModel.self) private var session
    let onFinish: () -> Void
    @State private var date = Calendar.current.date(byAdding: .year, value: -1, to: .now) ?? .now
    @State private var pairing: PairingModel?

    private var days: Int { PairingModel.daysTogether(since: date) }

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.l) {
            StepHeader("onboarding.date.title")

            VStack(spacing: YakinSpacing.xxs) {
                Text("onboarding.date.counter.prefix")
                    .font(YakinFont.headline)
                    .foregroundStyle(YakinColor.textSecondary)
                Text(days, format: .number)
                    .font(YakinFont.counter(.largeTitle, weight: .heavy))
                    .scaleEffect(1.8)
                    .padding(.vertical, YakinSpacing.m)
                    .foregroundStyle(YakinColor.accent)
                    .contentTransition(.numericText(value: Double(days)))
                    .animation(.spring(duration: 0.35), value: days)
                // Plural without the number in the text: separate keys (Xcode rejects plural variations here).
                Text(days == 1 ? LocalizedStringKey("onboarding.date.counter.suffix.one") : LocalizedStringKey("onboarding.date.counter.suffix.other"))
                    .font(YakinFont.headline)
                    .foregroundStyle(YakinColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("widget.daysTogether \(days)"))

            DatePicker("onboarding.date.picker", selection: $date, in: ...Date.now, displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)

            Spacer(minLength: 0)

            PrimaryButton("common.save", isLoading: pairing?.isWorking ?? false) {
                Task {
                    await pairing?.setRelationshipStart(LocalDate(date, in: .current))
                    onFinish()
                }
            }
            Button("common.skip", action: onFinish)
                .buttonStyle(.yakinSecondary)
        }
        .padding(YakinSpacing.l)
        .yakinScreen()
        .onAppear {
            if pairing == nil { pairing = PairingModel(session: session) }
            if let existing = session.couple?.relationshipStart {
                date = existing.startOfDay(in: .current)
            }
        }
    }
}

#Preview {
    let environment = AppEnvironment.preview(.waiting)
    StartDateView(onFinish: {}).environment(environment.session)
}
