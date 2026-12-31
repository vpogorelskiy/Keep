import Analytics
import BudgetsApi
import CoreUI
import FactoryKit
import Observation
import SwiftUI

/// The budget plan editor's sheet: the editor and the category picker it pushes.
struct BudgetEditorSheet: View {
    // MARK: - UI Structure

    var body: some View {
        NavigationStack(path: $path) {
            editor.result.view
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        CloseButton(action: { dismiss() }, tint: AppColors.Text.primary)
                    }
                }
                .actionHandler { action in
                    switch action as? BudgetsActions {
                    case let .addCategories(excludedCategoryIds):
                        path.append(CategoryPickerDestination(excludedCategoryIds: excludedCategoryIds))
                    case .closeEditor:
                        dismiss()
                    case .editPlan, .createPlan, .openBudget, nil:
                        // Sent by the Budget tab and Home, not by the editor.
                        break
                    }
                }
                .navigationDestination(for: CategoryPickerDestination.self) { destination in
                    Container.shared.budgetsViewsFactory()
                        .buildCategoryPickerView(excludedCategoryIds: destination.excludedCategoryIds) { ids in
                            editor.result.context.addCategories(ids)
                            if !path.isEmpty {
                                path.removeLast()
                            }
                        }
                }
        }
        .presentationDetents([.large])
        .trackSheetDismissal(.budgetEditor)
    }

    // MARK: - Private Variables

    /// Built once per presentation: the sheet's content runs again on every redraw.
    @State private var editor = BudgetEditorHolder()
    @State private var path = NavigationPath()
    @Environment(\.dismiss) private var dismiss
}

/// Keeps the editor the factory built, view and context, for the life of the sheet.
@MainActor
@Observable
private final class BudgetEditorHolder {
    // MARK: - Public Variables

    let result = Container.shared.budgetsViewsFactory().buildPlanEditorView()
}

private struct CategoryPickerDestination: Hashable {
    let excludedCategoryIds: Set<String>
}
