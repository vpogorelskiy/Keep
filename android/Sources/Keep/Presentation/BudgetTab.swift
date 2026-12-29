import BudgetsApi
import CoreUI
import FactoryKit
import SwiftUI

/// The Budget tab with its plan editor.
struct BudgetTab: View {
    // MARK: - UI Structure

    var body: some View {
        AndroidTabScreen {
            Container.shared.budgetsViewsFactory().buildBudgetView()
                .actionHandler { action in
                    switch action as? BudgetsActions {
                    case .editPlan, .createPlan: isEditorPresented = true
                    case .openBudget, .addCategories, .closeEditor, nil: break
                    }
                }
        }
        .sheet(isPresented: $isEditorPresented) {
            BudgetEditorSheet()
                .sheetEdgeBackground()
        }
    }

    // MARK: - Private Variables

    @State private var isEditorPresented = false
}
