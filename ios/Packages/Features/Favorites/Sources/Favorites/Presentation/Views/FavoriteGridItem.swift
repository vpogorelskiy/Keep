import Assets
import CoreUI
import SwiftUI

/// A Favorites grid tile with the edit-mode delete badge. Tiles are all the same height: a
/// favorite without a fixed amount shows "Any amount".
struct FavoriteGridItem: View {
    // MARK: - Public Variables

    let display: FavoriteDisplay
    let isEditMode: Bool
    let onTap: () -> Void
    let onDelete: () -> Void
    /// VoiceOver alternatives to drag-to-reorder, offered in edit mode.
    let onMoveEarlier: () -> Void
    let onMoveLater: () -> Void
    /// The tile's UI test identifier; Home uses its own (`UITestIdentifiers.Home.favorite`).
    var tileIdentifier: String?

    // MARK: - UI Structure

    var body: some View {
        FavoriteTile(
            iconId: display.iconId,
            title: display.title,
            amount: display.amount,
            kind: display.kind,
            anyAmountText: Strings.Common.anyAmount,
            action: onTap
        )
        .accessibilityIdentifier(tileIdentifier ?? UITestIdentifiers.Favorites.row(name: display.accessibilityName))
        .screenReaderActions {
            if isEditMode {
                Button(Strings.Favorites.moveEarlier, action: onMoveEarlier)
                Button(Strings.Favorites.moveLater, action: onMoveLater)
            }
        }
        .overlay(alignment: .topTrailing) {
            if isEditMode {
                deleteBadge
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }

    private var deleteBadge: some View {
        Button(action: onDelete) {
            Image(icon: Icons.Common.closeCircle)
                .resizable()
                .circleSymbolStyle(AppColors.onAccent, on: AppColors.Money.negative)
                .frame(width: Constants.badgeSize, height: Constants.badgeSize)
                .frame(width: Size.touchTarget, height: Size.touchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(
            x: Size.touchTarget / 2 - Constants.badgeSize / 2 - Constants.badgeOffset,
            y: -(Size.touchTarget / 2 - Constants.badgeSize / 2 - Constants.badgeOffset)
        )
        // "Delete, Coffee": every badge reads differently to VoiceOver.
        .accessibilityLabel(Strings.Common.delete)
        .accessibilityValue(display.title)
        .accessibilityIdentifier(UITestIdentifiers.Favorites.deleteButton(name: display.accessibilityName))
    }

    // MARK: - Constants

    private enum Constants {
        static let badgeSize: CGFloat = 22
        static let badgeOffset: CGFloat = 6
    }
}

#if !os(Android)
// MARK: - Preview

#Preview {
    let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.sm), count: 3)
    let coffee = FavoriteDisplay(
        iconId: "cafe",
        title: "Coffee",
        subtitle: nil,
        amount: "$4.50",
        kind: .expense,
        accessibilityName: "Coffee"
    )
    let groceries = FavoriteDisplay(
        iconId: "salad",
        title: "Groceries",
        subtitle: nil,
        amount: nil,
        kind: .expense,
        accessibilityName: "Groceries"
    )
    LazyVGrid(columns: columns, spacing: Spacing.sm) {
        FavoriteGridItem(display: coffee, isEditMode: false, onTap: {}, onDelete: {}, onMoveEarlier: {}, onMoveLater: {})
        FavoriteGridItem(display: groceries, isEditMode: true, onTap: {}, onDelete: {}, onMoveEarlier: {}, onMoveLater: {})
        FavoriteTile(addTitle: "New Favorite") {}
    }
    .padding(Spacing.md)
    .background(AppColors.Background.grouped)
}
#endif
