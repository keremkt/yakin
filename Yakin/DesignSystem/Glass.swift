import SwiftUI
import YakinUI

extension View {
    /// Liquid Glass on iOS 26+, `.ultraThinMaterial` on iOS 18–25.
    ///
    /// Use only for floating controls (shutter bar, mode picker). Never on photos or notes:
    /// content stays sharp and full color (CLAUDE.md §5.4).
    /// `nonisolated` like SwiftUI's own modifiers, so it also works inside builder closures
    /// that are not main-actor isolated (e.g. PhotosPicker's label).
    @ViewBuilder
    nonisolated func yakinGlass<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(interactive ? Glass.regular.interactive(true) : Glass.regular, in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
        }
    }
}

/// A floating capsule bar for controls, e.g. the camera mode picker and shutter row.
struct GlassBar<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(spacing: YakinSpacing.s) {
            content
        }
        .padding(.horizontal, YakinSpacing.m)
        .padding(.vertical, YakinSpacing.s)
        .yakinGlass(in: .capsule, interactive: true)
    }
}

#Preview("Glass bar") {
    ZStack(alignment: .bottom) {
        LinearGradient(
            colors: [Color(hex: 0xF7B267), Color(hex: 0xE5484D), Color(hex: 0x6D597A)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        GlassBar {
            ForEach(["gallery.mode.photo", "gallery.mode.note", "gallery.mode.doodle"], id: \.self) { key in
                Text(LocalizedStringKey(key))
                    .font(YakinFont.callout.weight(.semibold))
                    .padding(.horizontal, YakinSpacing.s)
                    .padding(.vertical, YakinSpacing.xs)
            }
        }
        .padding(.bottom, YakinSpacing.xl)
    }
}
