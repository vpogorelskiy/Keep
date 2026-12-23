import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CombineCompat
import CoreDomain
import CoreUI
import CoreUtilities
import FavoritesApi
import Foundation
import Icons
import Observation
import SwiftUI

/// What the favorites list and grid read and change.
public protocol FavoritesViewModelDeps {
    var observeFavoritesUseCase: ObserveFavoritesUseCase { get }
    var deleteFavoriteUseCase: DeleteFavoriteUseCase { get }
    var updateFavoritesOrderUseCase: UpdateFavoritesOrderUseCase { get }
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var analytics: any AnalyticsService { get }
}

@MainActor
@Observable
public final class FavoritesViewModel {
    public typealias Deps = FavoritesViewModelDeps

    // MARK: - Public Variables

    public private(set) var favorites: [Favorite] = []
    public private(set) var accounts: [Account] = []
    public private(set) var categories: [SpendingCategory] = []
    public private(set) var isLoading = true
    public private(set) var error: String?
    public var isEditMode = false

    public static let gridColumns = 3

    public var hasFavorites: Bool {
        !favorites.isEmpty
    }

    /// What the Home tab's Favorites section shows.
    var homeGrid: HomeFavoritesGrid {
        HomeFavoritesGrid(favorites: favorites)
    }

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Follows favorites, accounts and categories until the calling task is cancelled. The screen calls it
    /// from `.task`; when it runs again, each list starts with its current value.
    public func observe() async {
        async let categories: Void = observeCategories()
        async let accounts: Void = observeAccounts()
        await observeFavorites()
        _ = await (categories, accounts)
    }

    public func deleteFavorite(id: String) {
        Task {
            do {
                try await deps.deleteFavoriteUseCase.execute(id: id)
            } catch {
                Logger.shared.error("[Favorites] Failed to delete favorite \(id): \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .favorite, operation: .delete)
                self.error = error.localizedDescription
            }
        }
    }

    public func moveFavorites(from source: IndexSet, to destination: Int) {
        let previous = favorites
        var reordered = favorites
        reordered.move(fromOffsets: source, toOffset: destination)
        favorites = reordered
        Task {
            do {
                try await deps.updateFavoritesOrderUseCase.execute(favorites: reordered)
            } catch {
                Logger.shared.error("[Favorites] Failed to save the new order: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .favorite, operation: .write)
                self.error = error.localizedDescription
                // The store still holds the old order; a newer list from the stream is left alone.
                if favorites == reordered {
                    favorites = previous
                }
            }
        }
    }

    /// Moves a favorite one place towards the start (VoiceOver action in the grid). No-op for the first.
    public func moveFavoriteEarlier(id: String) {
        guard let index = favorites.firstIndex(where: { $0.id == id }), index > 0 else { return }
        moveFavorites(from: IndexSet(integer: index), to: index - 1)
    }

    /// Moves a favorite one place towards the end (VoiceOver action in the grid). No-op for the last.
    public func moveFavoriteLater(id: String) {
        guard let index = favorites.firstIndex(where: { $0.id == id }), index < favorites.count - 1 else { return }
        // `move(fromOffsets:toOffset:)` inserts before `toOffset`, so one place later is index + 2.
        moveFavorites(from: IndexSet(integer: index), to: index + 2)
    }

    public func categoryIcon(for categoryId: String?) -> String? {
        categoryId.flatMap { categoriesById[$0]?.icon }
    }

    public func categoryName(for categoryId: String?) -> String {
        categoryId.flatMap { categoriesById[$0]?.name } ?? ""
    }

    public func accountName(for accountId: String) -> String {
        accountsById[accountId]?.name ?? ""
    }

    public func accountCurrencyCode(for accountId: String) -> String? {
        accountsById[accountId]?.currencyCode
    }

    /// Everything a grid tile or list row shows for `favorite`.
    func display(for favorite: Favorite) -> FavoriteDisplay {
        FavoriteDisplay(
            iconId: iconId(for: favorite),
            title: title(for: favorite),
            subtitle: subtitle(for: favorite),
            amount: amountText(for: favorite),
            kind: favorite.type.moneyKind,
            accessibilityName: description(of: favorite) ?? favorite.id
        )
    }

    // MARK: - Private Variables

    /// Rebuilt when accounts or categories change, not on every lookup: each tile does several.
    private var accountsById: [String: Account] = [:]
    private var categoriesById: [String: SpendingCategory] = [:]

    private let deps: Deps
}

// MARK: - Private Methods

private extension FavoritesViewModel {
    func observeCategories() async {
        // TODO(KEEP-136): read the stream itself once the use case returns one.
        for await categories in deps.observeCategoriesUseCase.execute().updates() {
            self.categories = categories
            // Synced data could hold a duplicate id; keep the first instead of trapping.
            categoriesById = Dictionary(categories.map { ($0.id, $0) }) { first, _ in first }
        }
    }

    func observeAccounts() async {
        for await accounts in deps.observeAccountsUseCase.execute() {
            self.accounts = accounts
            accountsById = Dictionary(accounts.map { ($0.id, $0) }) { first, _ in first }
        }
    }

    func observeFavorites() async {
        for await favorites in deps.observeFavoritesUseCase.execute() {
            self.favorites = favorites.sorted { $0.order < $1.order }
            isLoading = false
        }
    }

    /// The description, or `nil` when it is missing or blank.
    func description(of favorite: Favorite) -> String? {
        guard let description = favorite.description, !description.isEmpty else { return nil }
        return description
    }

    /// The description, or the category name when there is none.
    func title(for favorite: Favorite) -> String {
        description(of: favorite) ?? categoryName(for: favorite.categoryId)
    }

    /// The category's icon. Without one: the transfer icon for transfers (as transaction rows show
    /// them), otherwise the catalogue's default category icon.
    func iconId(for favorite: Favorite) -> String {
        if let icon = categoryIcon(for: favorite.categoryId) {
            return icon
        }
        return favorite.type == .transfer ? Icons.Transactions.TransactionType.transfer : CatalogIconID.category
    }

    func subtitle(for favorite: Favorite) -> String? {
        if favorite.type == .transfer {
            let from = accountName(for: favorite.accountId)
            let to = favorite.toAccountId.map(accountName(for:)) ?? ""
            return joined(from, to, format: Strings.Common.subtitleTransfer(from:to:))
        }
        let category = categoryName(for: favorite.categoryId)
        let account = accountName(for: favorite.accountId)
        return joined(category, account, format: Strings.Common.subtitleDetails(category:account:))
    }

    /// Both parts through `format`; only one when the other is unknown; `nil` when neither is known.
    func joined(_ first: String, _ second: String, format: (String, String) -> String) -> String? {
        switch (first.isEmpty, second.isEmpty) {
        case (false, false): format(first, second)
        case (false, true): first
        case (true, false): second
        case (true, true): nil
        }
    }

    func amountText(for favorite: Favorite) -> String? {
        favorite.amount.map {
            FavoriteAmountFormatter.format($0.magnitude, currencyCode: accountCurrencyCode(for: favorite.accountId))
        }
    }
}
