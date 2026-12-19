import CoreDomain
import SwiftUI

/// Context for wiring the account and category pickers when the Recurring form is shown by a
/// router.
@MainActor
public protocol RecurringRuleFormContext: AnyObject {
    /// The category type the category picker lists: the form's Expense or Income.
    var categoryType: CategoryType { get }
    func setAccount(accountId: String)
    func setCategory(categoryId: String)
}

/// Result of building the Recurring form; carries the view and the context for picker callbacks.
public struct RecurringRuleFormViewResult {
    public let view: AnyView
    public let context: RecurringRuleFormContext

    public init(
        view: AnyView,
        context: RecurringRuleFormContext
    ) {
        self.view = view
        self.context = context
    }
}

/// Builds the Recurring feature's views. AppUI routers show the rules list and the rule
/// form; the transaction form (Transactions) shows the Repeat sheet.
public protocol RecurringViewsFactory {
    /// Builds Settings › Manage › Recurring: the rules list. Its `RecurringRulesActions` (add, edit)
    /// are resolved by the router.
    @MainActor
    func buildRecurringRulesView() -> AnyView

    /// Builds New Recurring (`ruleId` nil) or Edit Recurring. Its `RecurringRuleFormActions` (account
    /// and category pickers) are resolved by the router through the returned context.
    @MainActor
    func buildRecurringRuleFormView(ruleId: String?) -> RecurringRuleFormViewResult

    /// Builds the Repeat sheet over Add, Edit and Copy transaction, on a working copy of `settings` (Monthly when nil).
    ///
    /// ✕ or a swipe down keeps the form's settings; ✓ hands the copy (nil for Never) to `onApply` and closes.
    /// `startDate` is the transaction's date, the schedule's start.
    @MainActor
    func buildRepeatSheet(
        settings: RepeatSettings?,
        startDate: Date,
        onApply: @escaping (RepeatSettings?) -> Void
    ) -> AnyView
}
