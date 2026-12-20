import AccountsApi
import Assets
import CategoriesApi
import Combine
import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import FavoritesApi
import Foundation
import Icons
import SwiftUI

/// Cross-module use cases the view model observes. Integration supplies them through
/// `FavoritesViewsFactoryImplDeps`.
public protocol FavoritesViewModelDeps {
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
}

@MainActor
public final class FavoritesViewModel: ObservableObject {
    public typealias Deps = FavoritesViewModelDeps

    // MARK: - Public Variables

    @Published public private(set) var favorites: [Favorite] = []
    @Published public private(set) var accounts: [Account] = []
    @Published public private(set) var categories: [SpendingCategory] = []
    @Published public private(set) var isLoading = true
    @Published public private(set) var error: String?
    @Published public var isEditMode = false

    public static let gridColumns = 3

    public var hasFavorites: Bool {
        !favorites.isEmpty
    }

    /// What the Home tab's Favorites section shows.
    var homeGrid: HomeFavoritesGrid {
        HomeFavoritesGrid(favorites: favorites)
    }

    // MARK: - Constructors

    nonisolated public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    /// Subscribes to favorites, accounts and categories. Safe to call more than once (the screen
    /// calls it from `.task`, which runs again after the view reappears).
    public func start() {
        guard !hasStarted else { return }
        hasStarted = true
        setupSubscriptions()
    }

    public func deleteFavorite(id: String) {
        Task {
            do {
                try await deleteFavoriteUseCase.execute(id: id)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    public func moveFavorites(from source: IndexSet, to destination: Int) {
        var reordered = favorites
        reordered.move(fromOffsets: source, toOffset: destination)
        favorites = reordered
        Task {
            do {
                try await updateFavoritesOrderUseCase.execute(favorites: reordered)
            } catch {
                self.error = error.localizedDescription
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

    private var cancellables = Set<AnyCancellable>()
    private var hasStarted = false
    /// Rebuilt when accounts or categories change, not on every lookup: each tile does several.
    private var accountsById: [String: Account] = [:]
    private var categoriesById: [String: SpendingCategory] = [:]

    @Injected(\.observeFavoritesUseCase)
    private var observeFavoritesUseCase: ObserveFavoritesUseCase
    @Injected(\.deleteFavoriteUseCase)
    private var deleteFavoriteUseCase: DeleteFavoriteUseCase
    @Injected(\.updateFavoritesOrderUseCase)
    private var updateFavoritesOrderUseCase: UpdateFavoritesOrderUseCase

    private let deps: Deps
}

// MARK: - Private Methods

private extension FavoritesViewModel {
    func setupSubscriptions() {
        deps.observeCategoriesUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] categories in
                self?.categories = categories
                // Synced data could hold a duplicate id; keep the first instead of trapping.
                self?.categoriesById = Dictionary(categories.map { ($0.id, $0) }) { first, _ in first }
            }
            .store(in: &cancellables)

        deps.observeAccountsUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] accounts in
                self?.accounts = accounts
                self?.accountsById = Dictionary(accounts.map { ($0.id, $0) }) { first, _ in first }
            }
            .store(in: &cancellables)

        observeFavoritesUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] favorites in
                self?.favorites = favorites.sorted { $0.order < $1.order }
                self?.isLoading = false
            }
            .store(in: &cancellables)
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
