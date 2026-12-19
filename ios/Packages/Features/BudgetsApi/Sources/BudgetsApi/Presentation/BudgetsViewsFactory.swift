import CoreDomain
import SwiftUI

/// Builds the Budgets screens. Navigation (sheets, pushes) is AppUI's: the screens send
/// `BudgetsActions`.
public protocol BudgetsViewsFactory {
    /// The Budget tab root.
    func buildBudgetView() -> AnyView

    /// Home's This month section: the current month against the plan, or spent and received with a
    /// "Plan your month" link. Hidden until loaded. Sends `openBudget` and `createPlan`.
    func buildHomeMonthCardView() -> AnyView

    /// The plan editor (a sheet): creates the plan when there is none.
    func buildPlanEditorView() -> BudgetPlanEditorViewResult

    /// Multi-select of expense top-level categories not in `excludedCategoryIds`; `onDone` gets the chosen ids.
    func buildCategoryPickerView(
        excludedCategoryIds: Set<String>,
        onDone: @escaping ([String]) -> Void
    ) -> AnyView
}

/// Lets the editor's router hand picked categories back to the editor.
public protocol BudgetPlanEditorContext: AnyObject {
    func addCategories(_ categoryIds: [String])
}

/// The editor view and the context its router uses.
public struct BudgetPlanEditorViewResult {
    // MARK: - Public Variables

    public let view: AnyView
    public let context: BudgetPlanEditorContext

    // MARK: - Constructors

    public init(
        view: AnyView,
        context: BudgetPlanEditorContext
    ) {
        self.view = view
        self.context = context
    }
}
