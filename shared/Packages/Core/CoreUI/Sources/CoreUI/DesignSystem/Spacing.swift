import SwiftUI

/// Consistent spacing system.
public enum Spacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 16
    public static let lg: CGFloat = 24
    public static let xl: CGFloat = 32
    public static let xxl: CGFloat = 48
}

public extension Spacing {
    public static var betweenSections: CGFloat { Self.sm }
}

/// Corner radius values.
public enum CornerRadius {
    /// `radius.control`: buttons inside cards, fields, keypad keys.
    public static let control: CGFloat = 10
    /// `radius.card`: cards and grouped sections.
    public static let card: CGFloat = 16
    /// `radius.sheet`: sheet top corners.
    public static let sheet: CGFloat = 28
    /// `radius.full`: capsules and circles.
    public static let circle: CGFloat = 9999
}

/// Standard sizes from the `size.*` tokens.
public enum Size {
    /// `size.touch-target`: minimum tappable size, glass buttons.
    public static let touchTarget: CGFloat = 44
    /// `size.icon-container`: Category Icon circle in rows.
    public static let iconContainer: CGFloat = 36
    /// `size.row`: list rows with an icon and subtitle.
    public static let row: CGFloat = 56
    /// `size.button`: full-width primary buttons.
    public static let button: CGFloat = 56
}

/// Common dimensions.
public enum Dimensions {
    public static let inputHeight: CGFloat = 44
    public static let iconSize: CGFloat = 30
    public static let avatarSize: CGFloat = 40
    public static let clearButtonSize: CGFloat = 20
}
