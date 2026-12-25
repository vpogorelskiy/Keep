import BudgetsApi
import CoreUI
import FactoryKit
import Observation
import SwiftUI

/// The budget plan editor sheet: its root and the pushed category picker.
struct BudgetEditorSheetHost: View {
    // MARK: - UI Structure

    var body: some View {
        BaseNavigationScreen(leadingButtonStyle: .close) { path in
            editor.result.view
                .budgetEditorRouter(path: path, context: editor.result.context)
        }
        .presentationDetents([.large])
    }

    // MARK: - Private Variables

    /// Built once per presentation (the content closure runs on every redraw).
    @State private var editor = BudgetEditorHolder()
}

/// Keeps the factory-built editor (view and its context) for the life of the sheet.
@MainActor
@Observable
private final class BudgetEditorHolder {
    // MARK: - Public Variables

    let result: BudgetPlanEditorViewResult

    // MARK: - Constructors

    init(factory: BudgetsViewsFactory = Container.shared.appUIDeps().budgetsViewsFactory) {
        result = factory.buildPlanEditorView()
    }
}

/// Resolves the editor's actions: Add category pushes the picker on the sheet's own stack; the picked
/// ids go back through the editor's context. Close/save/delete dismiss the sheet.
struct BudgetEditorRouterModifier: ViewModifier {
    // MARK: - Constructors

    init(
        path: Binding<NavigationPath>,
        context: BudgetPlanEditorContext
    ) {
        _path = path
        self.context = context
    }

    // MARK: - UI Structure

    func body(content: Content) -> some View {
        content
            .actionHandler { action in
                guard let action = action as? BudgetsActions else { return }
                switch action {
                case .addCategories:
                    path.append(action)
                case .closeEditor:
                    dismiss()
                case .editPlan, .createPlan, .openBudget:
                    // Sent by the Budget tab and Home, not by the editor.
                    break
                }
            }
            .navigationDestination(for: BudgetsActions.self) { action in
                if case let .addCategories(excluded) = action {
                    deps.budgetsViewsFactory.buildCategoryPickerView(excludedCategoryIds: excluded) { ids in
                        context.addCategories(ids)
                        path.removeLastIfPresent()
                    }
                }
            }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath
    @Environment(\.dismiss)
    private var dismiss
    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps

    private let context: BudgetPlanEditorContext
}

extension View {
    func budgetEditorRouter(
        path: Binding<NavigationPath>,
        context: BudgetPlanEditorContext
    ) -> some View {
        modifier(BudgetEditorRouterModifier(path: path, context: context))
    }
}
