import AccountsApi
import Assets
import SwiftUI

/// Builds the account form once and keeps it while it's on screen.
///
/// The factory returns the form's view model twice: inside the view and as the context the router drives.
/// Building in `body` would make a new pair on every re-render, and a picker's choice could go to a view
/// model the screen no longer shows.
struct AccountFormHost: View {
    // MARK: - Constructors

    init(
        destination: AccountFormDestination,
        path: Binding<NavigationPath>,
        accountsViewsFactory: AccountsViewsFactory
    ) {
        _path = path
        switch destination {
        case .add:
            title = Strings.Common.addAccount
            _form = State(initialValue: accountsViewsFactory.buildAddAccountView())
        case .edit(let id):
            title = Strings.Common.editAccount
            _form = State(initialValue: accountsViewsFactory.buildEditAccountView(accountId: id))
        }
    }

    // MARK: - UI Structure

    var body: some View {
        form.view
            .navigationTitle(title)
            .accountFormRouter(path: $path, context: form.context)
    }

    // MARK: - Private Variables

    private let title: String
    @State private var form: AccountFormViewResult
    @Binding private var path: NavigationPath
}
