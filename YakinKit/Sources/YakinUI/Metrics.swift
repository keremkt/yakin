#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI

/// 8 pt spacing grid.
public enum YakinSpacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let s: CGFloat = 12
    public static let m: CGFloat = 16
    public static let l: CGFloat = 24
    public static let xl: CGFloat = 32
    public static let xxl: CGFloat = 48
}

/// Corner radii (always used with `.continuous` style).
public enum YakinRadius {
    public static let card: CGFloat = 28
    public static let viewfinder: CGFloat = 44
    public static let small: CGFloat = 12
}

extension Shape where Self == RoundedRectangle {
    /// The standard card shape: 28 pt continuous corners.
    public static var yakinCard: RoundedRectangle {
        RoundedRectangle(cornerRadius: YakinRadius.card, style: .continuous)
    }
}
#endif
