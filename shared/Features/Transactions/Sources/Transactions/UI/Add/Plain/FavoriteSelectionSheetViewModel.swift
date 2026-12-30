#if canImport(SkipFuse)
import SkipFuse
#endif
import AccountsApi
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import FavoritesApi
import Foundation
import Icons
import Observation

/// What the favorite picker shows as selected. The cases are mutually exclusive by construction.
enum FavoriteSelection: Equatable {
    case none
    case favorite(id: String)
    case newName(String)
}

/// One favorite as a picker row.
struct FavoritePickerRow: Equatable {
    // MARK: - Public Variables

    let iconId: String
    let title: String
    /// "Category · Account", or "From → To" for transfers.
    let subtitle: String?
    /// Formatted without a sign; `nil` shows "Any amount".
    let amount: String?
    let kind: MoneyKind
}

/// The favorite picker opened by the star on Add Transaction: apply a favorite, or name a new one. Either
/// is saved with the transaction; the name never becomes the transaction's description (ADR 0066).
@MainActor
@Observable
final class FavoriteSelectionSheetViewModel {
    enum Action: Equatable {
        case applyFavorite(Favorite)
        case useName(String)
        case clearName
    }

    // MARK: - Public Variables

    var query: String = ""
    private(set) var selection: FavoriteSelection

    var pendingFavoriteName: String? {
        if case .newName(let name) = selection { return name }
        return nil
    }

    /// Whether a favorite is picked or a name typed: "Remove name" is offered.
    var hasName: Bool {
        selection != .none
    }

    var hasFavorites: Bool {
        !favorites.isEmpty
    }

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespaces)
    }

    var isSearching: Bool {
        !trimmedQuery.isEmpty
    }

    /// The most recently used favorites, shown above all favorites when there are enough of them
    /// for a shortcut to help. Empty while searching.
    var recentFavorites: [Favorite] {
        guard !isSearching, favorites.count > Constants.maxFavoritesWithoutRecentSection else { return [] }
        return Array(favorites.sorted { $0.updatedAt > $1.updatedAt }.prefix(Constants.maxRecentFavorites))
    }

    /// Every favorite in the user's order (as on Home and the Favorites screen). Empty while searching.
    var allFavorites: [Favorite] {
        isSearching ? [] : favorites
    }

    /// Favorites whose name, category or account contains the query.
    var searchResults: [Favorite] {
        guard isSearching else { return [] }
        let needle = trimmedQuery.lowercased()
        return favorites.filter { favorite in
            searchableTexts(of: favorite).contains { $0.lowercased().contains(needle) }
        }
    }

    /// Whether to offer "Use “…”": a non-empty query with no exact (case-insensitive) match among
    /// the favorites' names and the pending name. Partial matches ("Cof" vs "Coffee") still show it.
    var shouldShowAddRow: Bool {
        guard isSearching else { return false }
        let lower = trimmedQuery.lowercased()
        if favorites.contains(where: { ($0.description ?? "").lowercased() == lower }) { return false }
        if let pending = pendingFavoriteName, pending.lowercased() == lower { return false }
        return true
    }

    // MARK: - Constructors

    init(
        favorites: [Favorite],
        accounts: [Account],
        categories: [SpendingCategory],
        selection: FavoriteSelection,
        onAction: @escaping (Action) -> Void
    ) {
        self.favorites = favorites
        self.accounts = accounts
        self.categories = categories
        self.selection = selection
        self.onAction = onAction
    }

    // MARK: - Public Methods

    func applyFavorite(_ favorite: Favorite) {
        selection = .favorite(id: favorite.id)
        onAction(.applyFavorite(favorite))
    }

    /// Uses the current search input as a new favorite's name. Returns `false` for an empty
    /// query (the sheet stays open); on success the query is cleared and the sheet can dismiss.
    @discardableResult
    func addCurrentInput() -> Bool {
        let trimmed = trimmedQuery
        guard !trimmed.isEmpty else { return false }
        selection = .newName(trimmed)
        query = ""
        onAction(.useName(trimmed))
        return true
    }

    func clearName() {
        selection = .none
        query = ""
        onAction(.clearName)
    }

    func isFavoriteSelected(_ favorite: Favorite) -> Bool {
        selection == .favorite(id: favorite.id)
    }

    func row(for favorite: Favorite) -> FavoritePickerRow {
        FavoritePickerRow(
            iconId: iconId(for: favorite),
            title: title(for: favorite),
            subtitle: subtitle(for: favorite),
            amount: favorite.amount.map {
                CurrencyFormatter.format(amount: $0.magnitude.decimal, currencyCode: currencyCode(for: favorite.accountId))
            },
            kind: moneyKind(for: favorite.type)
        )
    }

    // MARK: - Private Variables

    private let favorites: [Favorite]
    private let accounts: [Account]
    private let categories: [SpendingCategory]
    private let onAction: (Action) -> Void

    // MARK: - Constants

    private enum Constants {
        static let maxFavoritesWithoutRecentSection = 5
        static let maxRecentFavorites = 3
    }
}

// MARK: - Private Methods

private extension FavoriteSelectionSheetViewModel {
    func searchableTexts(of favorite: Favorite) -> [String] {
        [
            favorite.description ?? "",
            categoryName(for: favorite.categoryId),
            accountName(for: favorite.accountId),
            favorite.toAccountId.map(accountName(for:)) ?? ""
        ]
    }

    func title(for favorite: Favorite) -> String {
        if let description = favorite.description, !description.isEmpty {
            return description
        }
        return categoryName(for: favorite.categoryId)
    }

    func iconId(for favorite: Favorite) -> String {
        if let categoryId = favorite.categoryId, let category = categories.first(where: { $0.id == categoryId }) {
            return category.icon ?? CatalogIconID.category
        }
        return favorite.type == .transfer ? Icons.Transactions.TransactionType.transfer : CatalogIconID.category
    }

    func subtitle(for favorite: Favorite) -> String? {
        let first: String
        let second: String
        let format: (String, String) -> String
        if favorite.type == .transfer {
            first = accountName(for: favorite.accountId)
            second = favorite.toAccountId.map(accountName(for:)) ?? ""
            format = Strings.Common.subtitleTransfer(from:to:)
        } else {
            first = categoryName(for: favorite.categoryId)
            second = accountName(for: favorite.accountId)
            format = Strings.Common.subtitleDetails(category:account:)
        }
        switch (first.isEmpty, second.isEmpty) {
        case (false, false): return format(first, second)
        case (false, true): return first
        case (true, false): return second
        case (true, true): return nil
        }
    }

    func moneyKind(for type: TransactionType) -> MoneyKind {
        switch type {
        case .expense: .expense
        case .income: .income
        case .transfer: .transfer
        }
    }

    func categoryName(for categoryId: String?) -> String {
        guard let categoryId else { return "" }
        return categories.first { $0.id == categoryId }?.name ?? ""
    }

    func accountName(for accountId: String) -> String {
        accounts.first { $0.id == accountId }?.name ?? ""
    }

    func currencyCode(for accountId: String) -> String {
        accounts.first { $0.id == accountId }?.currencyCode ?? ""
    }
}
