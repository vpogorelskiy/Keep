import AccountsApi
import Assets
import CoreUI
import FactoryKit
import SwiftUI

/// Resolves `AccountsActions` pushes: the account form (add/edit) and the Accounts list itself from
/// Home's Balance card. The Accounts list in Settings › Manage and the account pickers inside form
/// sheets push these on their sheet's stack. An add/edit action that reaches this handler outside a
/// sheet (the list pushed on Home) presents the account form sheet via `\.sheetPresenter`.
struct AccountsRouterModifier: ViewModifier {
    /// - Parameter registersDestinations: false for a section inside a scroll view (Home's Balance): it
    ///   only handles the actions, and the stack root registers the destinations once (`accountsRouter`).
    init(
        path: Binding<NavigationPath>,
        registersDestinations: Bool = true
    ) {
        _path = path
        self.registersDestinations = registersDestinations
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if registersDestinations {
            content
                .actionHandler(handle)
                .navigationDestination(for: AccountsActions.self, destination: destination)
        } else {
            content
                .actionHandler(handle)
        }
    }

    @Binding private var path: NavigationPath
    private let registersDestinations: Bool
    
    @Environment(\.sheetPresenter) private var sheetPresenter: SheetPresenter

    @Injected(\.appUIDeps)
    private var deps: any AppUIDeps
}

private extension AccountsRouterModifier {
    @ViewBuilder
    func destination(_ action: AccountsActions) -> some View {
        switch action {
        case .addAccount:
            let result = deps.accountsViewsFactory.buildAddAccountView()
            result.view
                .navigationTitle(Strings.Common.addAccount)
                .accountFormRouter(path: $path, context: result.context)
        case .editAccount(let id):
            let result = deps.accountsViewsFactory.buildEditAccountView(accountId: id)
            result.view
                .navigationTitle(Strings.Common.editAccount)
                .accountFormRouter(path: $path, context: result.context)
        case .selectAccount:
            // Never pushed here: the management list opens the edit form on a row tap,
            // and the account pickers intercept the selection and pop before it reaches a stack.
            EmptyView()
        case .showAccounts:
            // Home's Balance card. The pushed list needs this handler itself (navigation.md).
            deps.accountsViewsFactory.buildAccountsListView(mode: .management)
                .actionHandler(handle)
        }
    }

    func handle(_ action: any ViewAction) {
        guard let action = action as? AccountsActions else { return }
        switch action {
        case .addAccount:
            sheetPresenter(.account(destination: .add))
        case .editAccount(let id):
            sheetPresenter(.account(destination: .edit(id: id)))
        case .selectAccount:
            // The pickers intercept it (and pop); no view dispatches it to this handler anymore.
            break
        case .showAccounts:
            path.append(AccountsActions.showAccounts)
        }
    }
}

extension View {
    func accountsRouter(path: Binding<NavigationPath>) -> some View {
        modifier(AccountsRouterModifier(path: path))
    }

    /// The accounts handler without destinations, for a view inside a scroll view; the stack root
    /// gets `accountsRouter` (ADR 0048).
    func accountsActionHandler(path: Binding<NavigationPath>) -> some View {
        modifier(AccountsRouterModifier(path: path, registersDestinations: false))
    }
}
