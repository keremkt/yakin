#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI

/// Type scale from CLAUDE.md §5.2. Every style is built on a text style, so Dynamic Type scales it.
public enum YakinFont {
    /// Screen titles. New York (system serif).
    public static let largeTitle = Font.system(.largeTitle, design: .serif, weight: .semibold)
    public static let title = Font.system(.title, design: .serif, weight: .semibold)
    public static let title2 = Font.system(.title2, design: .serif, weight: .semibold)
    public static let headline = Font.system(.headline)
    public static let body = Font.system(.body)
    public static let callout = Font.system(.callout)
    public static let footnote = Font.system(.footnote)
    public static let caption = Font.system(.caption)

    /// Notes: New York Italic on a paper card.
    public static func note(_ style: Font.TextStyle = .title3) -> Font {
        Font.system(style, design: .serif).italic()
    }

    /// Counters and numbers: SF Pro Rounded with fixed-width digits so they do not jiggle.
    public static func counter(_ style: Font.TextStyle = .largeTitle, weight: Font.Weight = .bold) -> Font {
        Font.system(style, design: .rounded, weight: weight).monospacedDigit()
    }
}
#endif
