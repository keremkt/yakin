import SwiftUI
import YakinFeatures
import YakinKit
import YakinUI

/// "Biz": counter and the couple. Streak, daily question and Wrapped arrive in later phases.
struct UsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionModel.self) private var session
    @State private var showsDatePicker = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: YakinSpacing.m) {
                    counterCard
                    coupleCard
                    if environment.isDemo {
                        DemoPartnerPanel()
                    }
                }
                .padding(YakinSpacing.m)
            }
            .navigationTitle("tab.us")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel(Text("settings.title"))
                }
            }
            .yakinScreen()
        }
        .sheet(isPresented: $showsDatePicker) {
            StartDateView(onFinish: { showsDatePicker = false })
        }
    }

    @ViewBuilder
    private var counterCard: some View {
        Card {
            if let start = session.couple?.relationshipStart {
                TimelineView(.everyMinute) { context in
                    let days = DayCounter.daysTogether(since: start, at: context.date, in: session.couple?.timeZone ?? .current)
                    VStack(alignment: .leading, spacing: YakinSpacing.xxs) {
                        Text("us.together")
                            .font(YakinFont.footnote)
                            .foregroundStyle(YakinColor.textSecondary)
                        Text("us.days \(days)")
                            .font(YakinFont.counter(.largeTitle, weight: .heavy))
                            .foregroundStyle(YakinColor.accent)
                            .contentTransition(.numericText())
                        Text("us.since \(start.startOfDay(in: .current).formatted(date: .long, time: .omitted))")
                            .font(YakinFont.footnote)
                            .foregroundStyle(YakinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onTapGesture { showsDatePicker = true }
                .accessibilityAddTraits(.isButton)
            } else {
                Button("us.setDate") { showsDatePicker = true }
                    .buttonStyle(.yakinSecondary)
            }
        }
    }

    private var coupleCard: some View {
        Card(raised: true) {
            HStack(spacing: YakinSpacing.m) {
                avatar(session.me?.displayName)
                Image(systemName: "heart.fill").foregroundStyle(YakinColor.accent)
                avatar(session.partner?.displayName)
                Spacer()
            }
        }
    }

    private func avatar(_ name: String?) -> some View {
        VStack(spacing: YakinSpacing.xxs) {
            Text(verbatim: String(name?.prefix(1) ?? "·"))
                .font(YakinFont.title2)
                .frame(width: 56, height: 56)
                .background(YakinColor.accentSoft, in: .circle)
            Text(verbatim: name ?? "")
                .font(YakinFont.footnote)
                .foregroundStyle(YakinColor.textSecondary)
        }
        .foregroundStyle(YakinColor.textPrimary)
    }
}

#Preview {
    let environment = AppEnvironment.preview(.paired)
    UsView()
        .environment(environment)
        .environment(environment.session)
        .task { await environment.session.refresh() }
}
