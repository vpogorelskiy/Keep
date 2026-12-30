import CoreUI
import Foundation

/// What the Budgets screens ask AppUI to do.
public enum BudgetsActions: ViewAction {
    /// Budget tab: open the editor for the existing plan.
    case editPlan
    /// Budget tab or Home's "Plan your month": create a plan.
    case createPlan
    /// Home's This month card: switch to the Budget tab.
    case openBudget
    /// Editor: pick categories to add; `excludedCategoryIds` are already in the plan.
    case addCategories(excludedCategoryIds: Set<String>)
    /// Editor: saved, deleted or cancelled.
    case closeEditor

    public var id: String {
        switch self {
        case .editPlan: "editPlan"
        case .createPlan: "createPlan"
        case .openBudget: "openBudget"
        case let .addCategories(ids): "addCategories-\(ids.sorted().joined(separator: ","))"
        case .closeEditor: "closeEditor"
        }
    }
}
