import Assets
import CoreUI
import SwiftUI

/// A favorite in the list layout: a money row that shows "Any amount" when there is no fixed
/// amount.
struct FavoriteRow: View {
    // MARK: - Public Variables

    let display: FavoriteDisplay
    let onTap: () -> Void

    // MARK: - UI Structure

    var body: some View {
        Button(action: onTap) {
            MoneyRow(
                iconId: display.iconId,
                title: display.title,
                subtitle: display.subtitle,
                trailing: display.amount.map(MoneyRow.Trailing.amount) ?? .placeholder(Strings.Common.anyAmount),
                kind: display.kind,
                showsSeparator: true
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Favorites.row(name: display.accessibilityName))
    }
}
