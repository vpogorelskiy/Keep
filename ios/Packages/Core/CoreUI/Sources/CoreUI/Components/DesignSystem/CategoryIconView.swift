import Icons
import SwiftUI

/// A category's ColorfulIcon centered in a neutral circle. One look for categories everywhere
/// (Transactions, Favorites, Overview, Categories).
public struct CategoryIconView: View {
    public enum IconSize {
        /// 28pt: subcategory rows, small lists.
        case small
        /// 36pt: standard list rows.
        case medium
        /// 44pt: form previews.
        case large

        var diameter: CGFloat {
            switch self {
            case .small: 28
            case .medium: Size.iconContainer
            case .large: Size.touchTarget
            }
        }
    }

    private let iconId: String
    private let size: IconSize
    private let level: CardLevel
    private let tint: Color

    /// - Parameters:
    ///   - level: the surface the icon sits on. On a raised card (inside sheets) the circle uses the
    ///     sheet color, because the usual icon container color matches the raised card in Dark.
    ///   - tint: the color of symbol icons (SF or custom symbols). Catalogue images keep their colors.
    public init(
        iconId: String,
        size: IconSize = .medium,
        on level: CardLevel = .surface,
        tint: Color = AppColors.Text.secondary
    ) {
        self.iconId = iconId
        self.size = size
        self.level = level
        self.tint = tint
    }

    public var body: some View {
        CatalogOrSystemIcon(iconId: iconId)
            .foregroundStyle(tint)
            .frame(width: size.diameter * Constants.imageRatio, height: size.diameter * Constants.imageRatio)
            .frame(width: size.diameter, height: size.diameter)
            .background(circleColor, in: Circle())
            .accessibilityHidden(true)
    }

    private var circleColor: Color {
        level == .raised ? AppColors.Background.sheet : AppColors.Background.iconContainer
    }

    private enum Constants {
        /// The icon takes 22pt of a 36pt circle in the mockups.
        static let imageRatio: CGFloat = 22.0 / 36.0
    }
}

#if !os(Android)
#Preview {
    HStack(spacing: Spacing.md) {
        CategoryIconView(iconId: "salad", size: .small)
        CategoryIconView(iconId: "coffee")
        CategoryIconView(iconId: "bus", size: .large, on: .raised)
    }
    .padding()
}
#endif
