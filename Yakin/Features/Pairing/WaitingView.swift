import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// Partner has not joined yet (CLAUDE.md §6.2): demo widget, resend, live counter.
struct WaitingView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionModel.self) private var session
    @State private var pairing: PairingModel?
    @State private var showsCodeEntry = false
    @State private var showsDatePicker = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: YakinSpacing.l) {
                StepHeader("waiting.title", subtitle: "waiting.subtitle")

                // What the widget will look like.
                NoteCardView(text: String(localized: "waiting.demoNote"), style: .butter, signature: String(localized: "waiting.demoSignature"))
                    .frame(height: 170)
                    .rotationEffect(.degrees(-2))
                    .padding(.horizontal, YakinSpacing.xs)
                    .accessibilityLabel(Text("waiting.demoWidget"))

                if let start = session.couple?.relationshipStart {
                    Card {
                        TimelineView(.everyMinute) { context in
                            let days = DayCounter.daysTogether(since: start, at: context.date, in: session.couple?.timeZone ?? .current)
                            VStack(alignment: .leading, spacing: YakinSpacing.xxs) {
                                Text("us.together")
                                    .font(YakinFont.footnote)
                                    .foregroundStyle(YakinColor.textSecondary)
                                Text("us.days \(days)")
                                    .font(YakinFont.counter(.title))
                                    .foregroundStyle(YakinColor.textPrimary)
                                    .contentTransition(.numericText())
                            }
                        }
                    }
                } else {
                    Button("waiting.setDate") { showsDatePicker = true }
                        .buttonStyle(.yakinSecondary)
                }

                if let invite = pairing?.invite {
                    InviteCodeCard(code: invite.code)
                    InviteShareButton(code: invite.code, partnerHint: nil)
                }
                Button("pairing.haveCode") { showsCodeEntry = true }
                    .buttonStyle(.yakinSecondary)

                if environment.isDemo {
                    Button("waiting.demo.join") {
                        Task {
                            if let backend = session.backend as? InMemoryBackend {
                                await backend.simulatePartnerJoined(Profile(id: UUID(), displayName: "Elif"))
                                await session.refresh()
                            }
                        }
                    }
                    .buttonStyle(.yakinSecondary)
                }
            }
            .padding(YakinSpacing.l)
        }
        .yakinScreen()
        .task {
            let model = pairing ?? PairingModel(session: session)
            pairing = model
            await model.loadInvite()
            await model.waitForPartner()
        }
        .sheet(isPresented: $showsCodeEntry) {
            if let pairing {
                CodeEntryView(pairing: pairing).presentationDetents([.medium])
            }
        }
        .sheet(isPresented: $showsDatePicker) {
            StartDateView(onFinish: { showsDatePicker = false })
        }
    }
}

#Preview {
    let environment = AppEnvironment.preview(.waiting)
    WaitingView().environment(environment).environment(environment.session)
}
