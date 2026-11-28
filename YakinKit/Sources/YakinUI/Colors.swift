#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI
import UIKit

/// Color tokens from CLAUDE.md §5.1. Each token resolves to its light or dark value
/// from the trait collection, so it works in the app, in widgets and in previews.
public enum YakinColor {
    public static let bg = dynamic(light: 0xFBF7F3, dark: 0x120E10)
    public static let surface = dynamic(light: 0xFFFFFF, dark: 0x1C1719)
    public static let surfaceRaised = dynamic(light: 0xF3ECE6, dark: 0x262023)
    public static let textPrimary = dynamic(light: 0x1C1517, dark: 0xF6EFEF)
    public static let textSecondary = dynamic(light: 0x6E6266, dark: 0xA89CA0)
    /// "Nar" (pomegranate).
    public static let accent = dynamic(light: 0xE5484D, dark: 0xFF6369)
    /// "Şeftali" (peach).
    public static let accentSoft = dynamic(light: 0xFFD8C2, dark: 0x5A3328)
    public static let success = dynamic(light: 0x30A46C, dark: 0x3DD68C)

    /// Text color on top of `accent` (buttons). Cream rather than pure white, matching the icon.
    public static let onAccent = Color(hex: 0xFFF8F1)

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension Color {
    /// `Color(hex: 0xE5484D)`.
    public init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif
