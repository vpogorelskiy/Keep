import AccountsApi
import Analytics
import BudgetsApi
import CoreUI
import FavoritesApi
import OverviewApi
import RecurringApi
import TransactionsApi
import WalletPaymentsApi

/// The analytics event of a view's action, or `nil` for an action that isn't tracked.
///
/// Each app's root puts it into `viewActionAnalyticsHandler`.
public enum ViewActionAnalyticsMapper {
    // MARK: - Public Methods

    public static func event(for action: any ViewAction) -> AnalyticsEvent? {
        if let event = mapTransactions(action) { return event }
        if let event = mapSplit(action) { return event }
        if let event = mapFavorites(action) { return event }
        if let event = mapOverview(action) { return event }
        if let event = mapAccounts(action) { return event }
        if let event = mapRecurring(action) { return event }
        if let event = mapBudgets(action) { return event }
        if let event = mapWalletPayments(action) { return event }
        return nil
    }
}

// MARK: - Private Methods

private extension ViewActionAnalyticsMapper {
    static func mapTransactions(_ action: any ViewAction) -> AnalyticsEvent? {
        guard let action = action as? TransactionsNavigationActions else { return nil }
        switch action {
        case .editTransaction:
            return .transactionEditTapped
        case .editGroupTransaction:
            return nil
        case .editDraft:
            return nil
        case .addFavorite:
            return .favoriteAddTapped
        case .copyTransaction:
            return .transactionCopyTapped
        }
    }

    static func mapSplit(_ action: any ViewAction) -> AnalyticsEvent? {
        guard let action = action as? SplitTransactionActions else { return nil }
        switch action {
        case .requestSplit:
            return .transactionGroupAddTapped
        }
    }

    static func mapFavorites(_ action: any ViewAction) -> AnalyticsEvent? {
        guard let action = action as? FavoritesActions else { return nil }
        switch action {
        case .addTransaction:
            return .transactionAddTapped(entryPoint: .fab)
        case .addFavorite:
            return .favoriteAddTapped
        case .tapFavorite, .editFavorite:
            return nil
        case .showAllFavorites:
            // Navigation from Home; the Favorites screen view is tracked on its own.
            return nil
        }
    }

    static func mapOverview(_ action: any ViewAction) -> AnalyticsEvent? {
        guard let action = action as? OverviewActions else { return nil }
        switch action {
        case .tapCategory(_, let hasChildren, _):
            return .categoryTapped(hasChildren: hasChildren)
        case .showCategoryTransactions:
            // Navigation inside Overview; the Transactions screen view is tracked on its own.
            return nil
        }
    }

    /// Recurring rules: the screens they open are tracked on their own (`recurring_rules`,
    /// `add_recurring_rule`, `edit_recurring_rule`), and saves by the use cases.
    static func mapRecurring(_ action: any ViewAction) -> AnalyticsEvent? {
        if let action = action as? RecurringRulesActions {
            switch action {
            case .addRule, .editRule:
                return nil
            }
        }
        if let action = action as? RecurringRuleFormActions {
            switch action {
            case .selectAccount, .selectCategory:
                return nil
            }
        }
        return nil
    }

    /// Apple Pay: Merchants is tracked as its own screen (`apple_pay_merchants`).
    static func mapWalletPayments(_ action: any ViewAction) -> AnalyticsEvent? {
        guard let action = action as? WalletPaymentsActions else { return nil }
        switch action {
        case .openMerchants:
            return nil
        case .changeMerchantCategory:
            return .rowTapped(entityType: .merchantCategory)
        }
    }

    static func mapAccounts(_ action: any ViewAction) -> AnalyticsEvent? {
        guard let action = action as? AccountsActions else { return nil }
        switch action {
        case .selectAccount:
            return .accountSelected
        case .addAccount, .editAccount:
            return nil
        case .showAccounts:
            // Navigation from Home; the Accounts screen view is tracked on its own.
            return nil
        }
    }

    static func mapBudgets(_ action: any ViewAction) -> AnalyticsEvent? {
        guard let action = action as? BudgetsActions else { return nil }
        switch action {
        case .createPlan:
            return .budgetCreatePlanTapped
        case .editPlan:
            return .budgetEditPlanTapped
        case .addCategories, .closeEditor:
            return nil
        case .openBudget:
            // A tab switch from Home; the Budget screen view is tracked on its own.
            return nil
        }
    }
}
