import SwiftUI
import YakinKit
import YakinUI

/// Every design token and base component on one screen, for visual review in light and dark mode.
struct DesignSystemGalleryView: View {
    @State private var successTrigger = 0

    private let colors: [(name: String, color: Color)] = [
        ("bg", YakinColor.bg),
        ("surface", YakinColor.surface),
        ("surfaceRaised", YakinColor.surfaceRaised),
        ("textPrimary", YakinColor.textPrimary),
        ("textSecondary", YakinColor.textSecondary),
        ("accent", YakinColor.accent),
        ("accentSoft", YakinColor.accentSoft),
        ("success", YakinColor.success),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: YakinSpacing.xl) {
                section("gallery.colors") { colorGrid }
                section("gallery.typography") { typography }
                section("gallery.buttons") { buttons }
                section("gallery.cards") { cards }
                section("gallery.glass") { glass }
                section("gallery.haptics") { haptics }
            }
            .padding(YakinSpacing.m)
        }
        .background(YakinColor.bg)
        .navigationTitle("gallery.title")
        .sensoryFeedback(.success, trigger: successTrigger)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: YakinSpacing.s) {
            Text(title)
                .font(YakinFont.title2)
                .foregroundStyle(YakinColor.textPrimary)
            content()
        }
    }

    private var colorGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: YakinSpacing.s)], spacing: YakinSpacing.s) {
            ForEach(colors, id: \.name) { token in
                VStack(spacing: YakinSpacing.xxs) {
                    RoundedRectangle(cornerRadius: YakinRadius.small, style: .continuous)
                        .fill(token.color)
                        .frame(height: 56)
                        .overlay {
                            RoundedRectangle(cornerRadius: YakinRadius.small, style: .continuous)
                                .strokeBorder(YakinColor.textSecondary.opacity(0.2))
                        }
                    Text(verbatim: token.name)
                        .font(YakinFont.caption)
                        .foregroundStyle(YakinColor.textSecondary)
                }
            }
        }
    }

    private var typography: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.s) {
            Text("app.tagline").font(YakinFont.largeTitle)
            Text("app.tagline").font(YakinFont.title2)
            Text("app.tagline").font(YakinFont.body)
            Text("gallery.counter \(487)").font(YakinFont.counter())
            NoteCardView(text: String(localized: "demo.note.default"), style: .butter, signature: SampleData.partner.displayName)
        }
        .foregroundStyle(YakinColor.textPrimary)
    }

    private var buttons: some View {
        VStack(spacing: YakinSpacing.s) {
            PrimaryButton("gallery.button.primary", systemImage: "paperplane.fill") { successTrigger += 1 }
            PrimaryButton("gallery.button.primary", isLoading: true) {}
            Button("gallery.button.secondary") {}.buttonStyle(.yakinSecondary)
        }
    }

    private var cards: some View {
        HStack(spacing: YakinSpacing.s) {
            Card {
                VStack(alignment: .leading) {
                    Text("gallery.counter.caption").font(YakinFont.footnote).foregroundStyle(YakinColor.textSecondary)
                    Text(487, format: .number).font(YakinFont.counter()).foregroundStyle(YakinColor.textPrimary)
                }
            }
            Card(raised: true) {
                VStack(alignment: .leading) {
                    Text(verbatim: "🔥").font(.largeTitle)
                    Text("gallery.streak \(12)").font(YakinFont.headline)
                }
            }
        }
    }

    private var glass: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0xF7B267), Color(hex: 0xE5484D), Color(hex: 0x6D597A)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            GlassBar {
                Text("gallery.mode.photo").font(YakinFont.callout.weight(.semibold))
                Text("gallery.mode.note").font(YakinFont.callout)
                Text("gallery.mode.doodle").font(YakinFont.callout)
            }
        }
        .frame(height: 160)
        .clipShape(.rect(cornerRadius: YakinRadius.card, style: .continuous))
    }

    private var haptics: some View {
        Button("gallery.heartbeat", systemImage: "heart.fill") {
            Haptics.shared.playHeartbeat()
        }
        .buttonStyle(.yakinSecondary)
    }
}

#Preview("Light") {
    NavigationStack { DesignSystemGalleryView() }
}

#Preview("Dark") {
    NavigationStack { DesignSystemGalleryView() }
        .preferredColorScheme(.dark)
}
