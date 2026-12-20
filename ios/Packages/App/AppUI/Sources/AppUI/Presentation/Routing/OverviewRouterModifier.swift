import CoreDomain
import CoreUI
import FactoryKit
import OverviewApi
import SwiftUI

private enum OverviewDestination: ViewAction {
    case categoryOverview(parentId: String, title: String, selectedPeriod: SelectedPeriod)

    var id: String {
        switch self {
        case let .categoryOverview(parentId, _, _):
            "overview.category.\(parentId)"
        }
    }
}

struct OverviewRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>) {
        _path = path
    }

    func body(content: Content) -> some View {
        content
            .actionHandler(handleOverviewAction)
            .navigationDestination(for: OverviewDestination.self) { destination in
                switch destination {
                case .categoryOverview(let parentId, let title, let selectedPeriod):
                    deps.overviewViewsFactory
                        .buildOverviewView(
                            parentCategoryId: parentId,
                            title: title,
                            initialSelectedPeriod: selectedPeriod
                        )
                        .overviewRouter(path: $path)
                }
            }
    }

    @Binding private var path: NavigationPath

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

private extension OverviewRouterModifier {
    func handleOverviewAction(_ action: any ViewAction) {
        guard let overviewAction = action as? OverviewActions else { return }

        switch overviewAction {
        case .tapCategory(let category, let hasChildren, let selectedPeriod):
            if hasChildren {
                path.append(
                    OverviewDestination.categoryOverview(
                        parentId: category.id,
                        title: category.name,
                        selectedPeriod: selectedPeriod
                    )
                )
            } else {
                path.append(
                    TransactionsDestination.list(
                        categoryIds: [category.id],
                        title: category.name,
                        selectedPeriod: selectedPeriod
                    )
                )
            }
        case let .showCategoryTransactions(categoryIds, title, selectedPeriod):
            path.append(
                TransactionsDestination.list(
                    categoryIds: categoryIds,
                    title: title,
                    selectedPeriod: selectedPeriod
                )
            )
        }
    }
}

extension View {
    func overviewRouter(path: Binding<NavigationPath>) -> some View {
        modifier(OverviewRouterModifier(path: path))
    }
}

