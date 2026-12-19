import CoreDomain
import CoreUI

/// The actions of the Overview screen.
public enum OverviewActions: ViewAction, Hashable {
    /// A category row: `hasChildren` is `true` when its subcategories have spending in the period
    /// (drill into them), otherwise the router opens the category's transactions.
    case tapCategory(category: SpendingCategory, hasChildren: Bool, selectedPeriod: SelectedPeriod)
    /// Transactions of exactly these categories: the parent alone ("No subcategory") or the parent
    /// with all its subcategories ("Show all transactions").
    case showCategoryTransactions(categoryIds: Set<String>, title: String, selectedPeriod: SelectedPeriod)

    public var id: String {
        switch self {
        case let .tapCategory(category, _, _):
            return "overview-tapCategory-\(category.id)"
        case let .showCategoryTransactions(categoryIds, _, _):
            return "overview-showCategoryTransactions-\(categoryIds.sorted().joined(separator: ","))"
        }
    }
}
