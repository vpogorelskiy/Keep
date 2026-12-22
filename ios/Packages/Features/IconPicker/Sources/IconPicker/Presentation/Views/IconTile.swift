import Assets
import CoreUI
import Icons
import SwiftUI

/// A catalogue icon on a raised square tile. Selection is an accent outline plus a check badge, never
/// colour alone. No visible label; VoiceOver reads the icon's localized name.
struct IconTile: View {
    // MARK: - Constructors

    init(
        iconId: String,
        name: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) {
        self.iconId = iconId
        self.name = name
        self.isSelected = isSelected
        self.action = action
    }

    // MARK: - UI Structure

    var body: some View {
        Button(action: action) {
            CatalogOrSystemIcon(iconId: iconId)
                .frame(width: Constants.iconSize, height: Constants.iconSize)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(AppColors.Background.surfaceRaised, in: tileShape)
                .overlay {
                    if isSelected {
                        tileShape.strokeBorder(AppColors.accent, lineWidth: Constants.selectionWidth)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        checkBadge
                    }
                }
                .contentShape(tileShape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(UITestIdentifiers.IconPicker.tile(iconId))
    }

    private var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: CornerRadius.control, style: .continuous)
    }

    private var checkBadge: some View {
        Image(icon: Icons.DesignSystem.confirm, weight: .bold)
            // swiftlint:disable:next fixed_font_size - the glyph fills a fixed-size badge on a fixed-size tile
            .font(.system(size: Constants.badgeGlyphSize, weight: .bold))
            .foregroundStyle(AppColors.onAccent)
            .frame(width: Constants.badgeSize, height: Constants.badgeSize)
            .background(AppColors.accent, in: Circle())
            .offset(x: Constants.badgeOffset, y: -Constants.badgeOffset)
            .accessibilityHidden(true)
    }

    // MARK: - Private Variables

    private let iconId: String
    private let name: String
    private let isSelected: Bool
    private let action: () -> Void

    // MARK: - Constants

    private enum Constants {
        static let iconSize: CGFloat = 40
        static let selectionWidth: CGFloat = 2
        static let badgeSize: CGFloat = 20
        static let badgeGlyphSize: CGFloat = 10
        static let badgeOffset: CGFloat = 4
    }
}
