import CoreDomain
import CoreUI
import FactoryKit
import OverviewApi
import SwiftUI
import Transactions
import TransactionsApi

/// The Overview tab: the charts, a category's subcategories and a category's transactions.
struct OverviewTab: View {
    // MARK: - Public Variables

    /// Opens the form a category's transaction list asks for.
    let onTransactionAction: (TransactionsNavigationActions) -> Void

    // MARK: - UI Structure

    var body: some View {
        AndroidTabScreen(path: $path) {
            Container.shared.overviewViewsFactory()
                .buildOverviewView(parentCategoryId: nil, title: nil, initialSelectedPeriod: nil)
                .actionHandler(handle)
                .navigationDestination(for: OverviewDestination.self) { destination in
                    switch destination {
                    case let .category(id, title, period):
                        Container.shared.overviewViewsFactory()
                            .buildOverviewView(parentCategoryId: id, title: title, initialSelectedPeriod: period)
                            .actionHandler(handle)
                    case let .transactions(categoryIds, period):
                        TransactionsScreen(viewModel: TransactionsViewModel(
                            deps: AndroidTransactionsListDeps(),
                            selectedCategoryIds: categoryIds,
                            initialSelectedPeriod: period
                        ))
                        .actionHandler { action in
                            guard let action = action as? TransactionsNavigationActions else { return }
                            onTransactionAction(action)
                        }
                    }
                }
        }
    }

    // MARK: - Private Variables

    @State private var path = NavigationPath()
}

// MARK: - Private Methods

private extension OverviewTab {
    func handle(_ action: any ViewAction) {
        guard let action = action as? OverviewActions else { return }
        switch action {
        case let .tapCategory(category, hasChildren, period):
            path.append(
                hasChildren
                    ? OverviewDestination.category(id: category.id, title: category.name, period: period)
                    : .transactions(categoryIds: [category.id], period: period)
            )
        case let .showCategoryTransactions(categoryIds, _, period):
            // No title: the list's own one covers it on iOS too.
            path.append(OverviewDestination.transactions(categoryIds: categoryIds, period: period))
        }
    }
}

/// What Overview pushes on its stack.
private enum OverviewDestination: Hashable {
    case category(id: String, title: String, period: SelectedPeriod)
    case transactions(categoryIds: Set<String>, period: SelectedPeriod)
}
