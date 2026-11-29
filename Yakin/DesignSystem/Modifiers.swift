import SwiftUI
import YakinUI

extension View {
    /// Shows an alert for a string catalog key and clears it on dismiss.
    func errorAlert(_ key: Binding<String?>) -> some View {
        alert(
            Text("error.title"),
            isPresented: Binding(get: { key.wrappedValue != nil }, set: { if !$0 { key.wrappedValue = nil } }),
            actions: { Button("common.ok") { key.wrappedValue = nil } },
            message: { Text(LocalizedStringKey(key.wrappedValue ?? "error.generic")) }
        )
    }

    /// Standard screen background.
    func yakinScreen() -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(YakinColor.bg.ignoresSafeArea())
    }
}

/// Big serif title + secondary subtitle used at the top of onboarding steps.
struct StepHeader: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey?

    init(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.xs) {
            Text(title)
                .font(YakinFont.largeTitle)
                .foregroundStyle(YakinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                Text(subtitle)
                    .font(YakinFont.body)
                    .foregroundStyle(YakinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Relative time like "2 dk. önce", refreshed every minute.
struct RelativeTimeText: View {
    let date: Date

    var body: some View {
        TimelineView(.everyMinute) { context in
            Text(Self.format(date, relativeTo: context.date))
        }
    }

    static func format(_ date: Date, relativeTo now: Date) -> String {
        if now.timeIntervalSince(date) < 60 { return String(localized: "time.justNow") }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
    }
}
