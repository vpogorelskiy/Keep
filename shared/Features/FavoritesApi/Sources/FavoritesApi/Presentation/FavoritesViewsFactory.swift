import CoreDomain
import SwiftUI

/// Context for wiring selection callbacks (category, account, color) when the add-favorite form is shown by a router.
public protocol FavoriteFormContext: AnyObject {
    var currentTransactionType: TransactionType { get }
    var newCategoryShortcutType: CategoryType { get }
    func setCategory(categoryId: String?)
    func setFromAccountId(accountId: String?)
    /// A transfer favorite's destination account.
    func setToAccountId(accountId: String?)
}

/// Result of building the add-favorite form view; carries the view and context for selection callbacks.
public struct FavoriteFormViewResult {
    public let view: AnyView
    public let context: FavoriteFormContext

    public init(view: AnyView, context: FavoriteFormContext) {
        self.view = view
        self.context = context
    }
}

/// Prefill data for the add-favorite form (e.g. after tapping a favorite).
public struct AddFavoritePrefill: Hashable {
    public var accountId: String?
    public var categoryId: String?
    public var type: TransactionType?
    public var description: String?
    public var amount: Amount?

    public init(
        accountId: String? = nil,
        categoryId: String? = nil,
        type: TransactionType? = nil,
        description: String? = nil,
        amount: Amount? = nil
    ) {
        self.accountId = accountId
        self.categoryId = categoryId
        self.type = type
        self.description = description
        self.amount = amount
    }
}

/// Factory for building Favorites feature views. Used by routers to obtain view instances while keeping action handling in the router.
public protocol FavoritesViewsFactory {
    /// Builds the main favorites list screen.
    func buildFavoritesListView() -> AnyView

    /// Builds the Favorites section of the Home tab: up to 9 tiles, "All favorites", and an add cell.
    ///
    /// It sends `FavoritesActions` (`tapFavorite`, `addFavorite`, `showAllFavorites`).
    func buildHomeFavoritesView() -> AnyView

    /// Builds the add-favorite form (no prefill). Returns view and context for selection callbacks.
    func buildAddFavoriteView() -> FavoriteFormViewResult

    /// Builds the add-favorite form with optional prefill.
    func buildAddFavoriteView(prefill: AddFavoritePrefill) -> FavoriteFormViewResult

    /// Builds the add-favorite form prefilled from an existing transaction (loads transaction in the form).
    func buildAddFavoriteView(transactionId: String) -> FavoriteFormViewResult

    /// Builds the form for editing an existing favorite.
    func buildEditFavoriteView(favoriteId: String) -> FavoriteFormViewResult
}
