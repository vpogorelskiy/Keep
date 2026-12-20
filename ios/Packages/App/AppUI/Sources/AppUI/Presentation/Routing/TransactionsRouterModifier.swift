import CoreDomain
import CoreUI
import CoreUtilities
import FactoryKit
import SwiftUI
import TransactionsApi

struct TransactionsRouterModifier: ViewModifier {
    init(path: Binding<NavigationPath>) {
        _path = path
    }

    func body(content: Content) -> some View {
        content
            .actionHandler(handleTransactionsAction)
            .navigationDestination(for: TransactionsDestination.self) { destination in
                switch destination {
                case let .list(categoryIds, title, selectedPeriod):
                    transactionsListDestinationView(
                        categoryIds: categoryIds,
                        title: title,
                        selectedPeriod: selectedPeriod
                    )
                }
            }
    }

    @Binding private var path: NavigationPath

    @Environment(\.sheetPresenter) private var sheetPresenter: SheetPresenter

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

private extension TransactionsRouterModifier {
    /// The pushed list gets this router's handler too.
    ///
    /// A destination takes the environment of the place where `navigationDestination` is attached, where
    /// another router's handler (which drops transaction actions) can be the nearest one — e.g. on the
    /// Overview tab.
    func transactionsListDestinationView(
        categoryIds: Set<String>,
        title: String,
        selectedPeriod: SelectedPeriod
    ) -> some View {
        deps.transactionsViewsFactory.buildTransactionsListView(
            categoryIds: categoryIds,
            initialSelectedPeriod: selectedPeriod
        )
        .navigationTitle(title)
        .actionHandler(handleTransactionsAction)
    }

    func handleTransactionsAction(_ someAction: any ViewAction) {
        guard let action = someAction as? TransactionsNavigationActions else {
            Logger.shared.error("\(Self.self) Received unhandled action: \(someAction)")
            return
        }
        switch action {
        case let .editTransaction(id):
            sheetPresenter(.transaction(destination: .edit(id: id)))
        case let .editGroupTransaction(id):
            sheetPresenter(.transaction(destination: .editGroup(id: id)))
        case let .editDraft(id):
            sheetPresenter(.transaction(destination: .editDraft(id: id)))
        case let .addFavorite(id):
            sheetPresenter(.favorite(destination: .addFromTransaction(id: id)))
        case let .copyTransaction(id):
            sheetPresenter(.transaction(destination: .copy(id: id)))
        }
    }
}

extension View {
    func transactionsRouter(path: Binding<NavigationPath>) -> some View {
        modifier(TransactionsRouterModifier(path: path))
    }
}
