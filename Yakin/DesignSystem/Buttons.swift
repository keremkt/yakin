import SwiftUI
import YakinUI

/// Filled capsule in the accent color. The main call to action on a screen ("Davet gönder").
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(YakinFont.headline)
            .foregroundStyle(YakinColor.onAccent)
            .frame(maxWidth: .infinity, minHeight: 56)
            .padding(.horizontal, YakinSpacing.l)
            .background(YakinColor.accent.opacity(isEnabled ? 1 : 0.4), in: .capsule)
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

/// Quiet capsule for secondary actions ("Kodum var").
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(YakinFont.headline)
            .foregroundStyle(YakinColor.textPrimary.opacity(isEnabled ? 1 : 0.4))
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, YakinSpacing.l)
            .background(YakinColor.surfaceRaised, in: .capsule)
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var yakinPrimary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var yakinSecondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// Primary button with an optional SF Symbol and a loading state.
struct PrimaryButton: View {
    private let titleKey: LocalizedStringKey
    private let systemImage: String?
    private let isLoading: Bool
    private let action: () -> Void

    init(_ titleKey: LocalizedStringKey, systemImage: String? = nil, isLoading: Bool = false, action: @escaping () -> Void) {
        self.titleKey = titleKey
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                label.opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView().tint(YakinColor.onAccent)
                }
            }
        }
        .buttonStyle(.yakinPrimary)
        .disabled(isLoading)
        .accessibilityAddTraits(isLoading ? .updatesFrequently : [])
    }

    @ViewBuilder private var label: some View {
        if let systemImage {
            Label(titleKey, systemImage: systemImage)
        } else {
            Text(titleKey)
        }
    }
}

#Preview("Buttons") {
    VStack(spacing: YakinSpacing.m) {
        PrimaryButton("gallery.button.primary", systemImage: "paperplane.fill") {}
        PrimaryButton("gallery.button.primary", isLoading: true) {}
        Button("gallery.button.secondary") {}.buttonStyle(.yakinSecondary)
        Button("gallery.button.secondary") {}.buttonStyle(.yakinPrimary).disabled(true)
    }
    .padding()
    .background(YakinColor.bg)
}
