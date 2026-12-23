import AccountsApi
import Assets
import SwiftUI

/// Keeps the first account form the factory builds while the form is on screen.
///
/// The factory returns the form's view model twice: inside the view and as the context the router drives.
/// `State` stores the first pair and ignores the ones built when the host is created again, so the view and the
/// router keep sharing one view model. The factory and the view model's `init` can therefore run more than once:
/// they only store and bind.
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
