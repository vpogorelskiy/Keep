import CoreDomain
import CoreUI

/// What a Favorites grid tile or list row shows for one favorite, worked out by
/// `FavoritesViewModel.display(for:)`.
struct FavoriteDisplay: Equatable {
    // MARK: - Public Variables

    let iconId: String
    let title: String
    /// "Category · Account", or "From → To" for transfers; `nil` when neither is known.
    let subtitle: String?
    /// The fixed amount formatted without a sign, or `nil` when the favorite has no fixed amount
    /// (views then show `Strings.Common.anyAmount`).
    let amount: String?
    /// Sets the amount's sign and color (`MoneyFormatting` in CoreUI).
    let kind: MoneyKind
    /// Names the tile or row in UI-test identifiers: the description, or the id when there is none.
    let accessibilityName: String
}

// MARK: - TransactionType

extension TransactionType {
    /// The `MoneyKind` that sets the sign and color of a favorite's amount.
    var moneyKind: MoneyKind {
        switch self {
        case .expense: .expense
        case .income: .income
        case .transfer: .transfer
        }
    }
}
