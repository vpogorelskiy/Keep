import CoreDomain
import CoreUI
import SwiftUI

/// The transaction form as a router sees it: current type and the callbacks for category and account selection.
@MainActor
public protocol TransactionFormContext: AnyObject {
    var currentTransactionType: TransactionType { get }
    /// The type of a category the user adds from the picker's shortcut: expense for a transfer.
    var newCategoryShortcutType: CategoryType { get }
    func setCategory(categoryId: String?)
    func setFromAccountId(accountId: String?)
    func setToAccountId(accountId: String?)
    /// Turns the form into a split transaction in place.
    ///
    /// The router calls it on the split button. It does nothing for a transfer, or when editing.
    func beginSplit()
}

/// A built transaction form: its view, and the context a router drives it through.
public struct TransactionFormViewResult {
    public let view: AnyView
    public let context: TransactionFormContext

    public init(view: AnyView, context: TransactionFormContext) {
        self.view = view
        self.context = context
    }
}

/// Builds the screens of the Transactions feature.
///
/// Routers use it to get view instances while keeping action handling in the router.
public protocol TransactionsViewsFactory {
    /// Builds the transactions list screen.
    func buildTransactionsListView() -> AnyView

    /// Builds the transactions list screen filtered by categories.
    ///
    /// - Parameters:
    ///   - categoryIds: The exact category ids to show, such as a category and its subcategories from
    ///     Overview's "Show all transactions". `nil` shows every category.
    ///   - initialSelectedPeriod: The period the date switcher starts with, for example when
    ///     navigating from Overview. `nil` keeps its default.
    func buildTransactionsListView(
        categoryIds: Set<String>?,
        initialSelectedPeriod: SelectedPeriod?
    ) -> AnyView

    /// Builds the transactions list screen filtered by account.
    func buildTransactionsListView(
        accountId: String
    ) -> AnyView

    /// Builds the form for a new transaction.
    @MainActor
    func buildAddTransactionView() -> TransactionFormViewResult

    /// Builds the form that edits the transaction `transactionId`.
    @MainActor
    func buildEditTransactionView(transactionId: String) -> TransactionFormViewResult

    /// Builds the form that edits the draft `transactionId`, with **Create draft** off.
    ///
    /// Used, for example, after confirming the draft from the list failed.
    @MainActor
    func buildEditDraftTransactionView(transactionId: String) -> TransactionFormViewResult

    /// Builds the form for a new transaction pre-filled from `copyFromTransactionId`.
    @MainActor
    func buildCopyTransactionView(copyFromTransactionId: String) -> TransactionFormViewResult

    /// Builds the form for a new transaction pre-filled from `prefill`, for example from a favorite.
    @MainActor
    func buildAddTransactionView(prefill: AddTransactionPrefill) -> TransactionFormViewResult
}
