import SwiftUI
import YakinKit
import YakinUI

/// Phase 0 root: entry points to the developer screens.
/// Replaced by onboarding and the three-tab layout in Phase 1.
struct RootView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: YakinSpacing.xs) {
                        Text("app.name")
                            .font(YakinFont.largeTitle)
                            .foregroundStyle(YakinColor.textPrimary)
                        Text("app.tagline")
                            .font(YakinFont.body)
                            .foregroundStyle(YakinColor.textSecondary)
                    }
                    .padding(.vertical, YakinSpacing.xs)
                }
                .listRowBackground(Color.clear)

                Section("root.section.developer") {
                    NavigationLink("root.widgetDemo") { WidgetDemoView() }
                    NavigationLink("root.designSystem") { DesignSystemGalleryView() }
                }

                Section("root.section.status") {
                    statusRow(
                        "root.status.appGroup",
                        isOK: environment.store != nil
                    )
                    statusRow(
                        "root.status.backend",
                        isOK: environment.configuration?.isBackendConfigured == true
                    )
                    if let problem = environment.setupProblem {
                        Text(verbatim: problem)
                            .font(YakinFont.footnote)
                            .foregroundStyle(YakinColor.accent)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(YakinColor.bg)
        }
    }

    private func statusRow(_ title: LocalizedStringKey, isOK: Bool) -> some View {
        LabeledContent(title) {
            Image(systemName: isOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isOK ? YakinColor.success : YakinColor.accent)
                .accessibilityLabel(isOK ? Text("common.ok") : Text("common.missing"))
        }
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.preview())
}
