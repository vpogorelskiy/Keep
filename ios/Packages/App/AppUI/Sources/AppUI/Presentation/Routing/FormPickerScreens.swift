import AccountsApi
import CategoriesApi
import CoreDomain
import CoreUI
import FactoryKit
import SwiftUI

/// Cross-feature selection screens shared by the form sheets (transaction and
/// favorite forms): the account picker and the category picker. Selecting calls
/// the callback (and pops, for accounts); the add/edit cases push further
/// destinations onto the enclosing `NavigationPath`, resolved by the router
/// modifiers composed on the sheet root.
struct FormPickerScreens {
    // MARK: - Constructors

    init(path: Binding<NavigationPath>) {
        _path = path
    }

    // MARK: - Public Methods

    func selectAccountScreen(
        title: String,
        handler: @escaping (String) -> Void
    ) -> some View {
        // The picker variant: a row tap selects the account, and no net worth card or Group-by
        // menu shows; its grouped sections follow the persisted grouping.
        deps.accountsViewsFactory.buildAccountsListView(mode: .selection)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .actionHandler { action in
                guard let accountsAction = action as? AccountsActions else { return }
                switch accountsAction {
                case .selectAccount(let id):
                    handler(id)
                    path.removeLastIfPresent()
                case .addAccount:
                    path.append(AccountsActions.addAccount)
                case .editAccount(let id):
                    path.append(AccountsActions.editAccount(id: id))
                case .showAccounts:
                    // Only Home's Balance card sends it; the account picker never does.
                    break
                }
            }
    }

    func categorySelectionScreen(
        title: String,
        filteredBy: CategoryType?,
        shortcutType: CategoryType,
        _ handler: @escaping (String) -> Void
    ) -> some View {
        deps.categoriesViewsFactory.buildCategorySelectionView(
            filteredBy: filteredBy,
            newCategoryShortcutType: shortcutType
        )
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .actionHandler { action in
            guard let categoryAction = action as? CategoriesActions else { return }
            switch categoryAction {
            case .selectCategory(let id):
                handler(id)
            case .addCategory(let type):
                path.append(CategoriesDestination.add(type: type))
            case .editCategory(let id):
                path.append(CategoriesDestination.edit(id: id))
            }
        }
    }

    // MARK: - Private Variables

    @Binding private var path: NavigationPath

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}
