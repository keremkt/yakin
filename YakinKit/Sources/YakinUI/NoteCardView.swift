#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI
import YakinKit

extension NoteStyle {
    /// Paper color. Paper stays light in Dark Mode (it is paper), so text on it is always dark.
    public var paperColor: Color {
        switch self {
        case .peach: Color(hex: 0xFFD8C2)
        case .butter: Color(hex: 0xFFF0B8)
        case .sage: Color(hex: 0xD9E8CB)
        case .sky: Color(hex: 0xCFE3F5)
        case .lilac: Color(hex: 0xE6DAF5)
        }
    }

    public static let inkColor = Color(hex: 0x1C1517)
}

/// A handwritten-feeling note on a colored paper card.
///
/// Used in the app (note mode, memories) and in widgets, so it must stay lightweight.
/// `fillsContainer` lets a widget stretch the paper edge to edge.
public struct NoteCardView: View {
    private let text: String
    private let style: NoteStyle
    private let fillsContainer: Bool
    private let signature: String?
    private let contentPadding: CGFloat

    /// - Parameters:
    ///   - fillsContainer: stretch to the available space and draw no paper of its own
    ///     (the caller provides it, e.g. as a widget container background).
    ///   - contentPadding: inner padding; widgets pass 0 and use their content margins.
    public init(
        text: String,
        style: NoteStyle = .default,
        signature: String? = nil,
        fillsContainer: Bool = false,
        contentPadding: CGFloat = YakinSpacing.m
    ) {
        self.text = text
        self.style = style
        self.signature = signature
        self.fillsContainer = fillsContainer
        self.contentPadding = contentPadding
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: YakinSpacing.xs) {
            Text(text)
                .font(YakinFont.note())
                .foregroundStyle(NoteStyle.inkColor)
                .multilineTextAlignment(.leading)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            if fillsContainer { Spacer(minLength: 0) }
            if let signature {
                Text(verbatim: "— \(signature)")
                    .font(YakinFont.note(.footnote))
                    .foregroundStyle(NoteStyle.inkColor.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(contentPadding)
        .frame(maxWidth: .infinity, maxHeight: fillsContainer ? .infinity : nil, alignment: .topLeading)
        .background {
            if !fillsContainer {
                RoundedRectangle.yakinCard
                    .fill(style.paperColor)
                    .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Note card", traits: .sizeThatFitsLayout) {
    VStack(spacing: YakinSpacing.m) {
        ForEach(NoteStyle.allCases, id: \.self) { style in
            NoteCardView(text: "Bugün seni çok özledim. Akşam ararım 🌙", style: style, signature: "Elif")
        }
    }
    .padding()
    .background(YakinColor.bg)
}
#endif
