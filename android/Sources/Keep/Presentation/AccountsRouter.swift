import AccountsApi
import Analytics
import Assets
import CoreUI
import CurrenciesApi
import FactoryKit
import SwiftUI

extension View {
    /// Resolves the account form pushed on `path`: from the accounts list in Settings and the account pickers.
    func accountsRouter(path: Binding<NavigationPath>) -> some View {
        navigationDestination(for: AccountFormDestination.self) { destination in
            AccountFormHost(destination: destination, path: path)
        }
    }
}

/// The account form, for a new account or an existing one.
enum AccountFormDestination: Hashable, Identifiable {
    case add
    case edit(id: String)

    // MARK: - Public Variables

    var id: String {
        switch self {
        case .add: "accounts.add"
        case .edit(let id): "accounts.edit.\(id)"
        }
    }

    // MARK: - Constructors

    /// `nil` for the actions that open no form.
    init?(_ action: AccountsActions) {
        switch action {
        case .addAccount: self = .add
        case .editAccount(let id): self = .edit(id: id)
        case .selectAccount, .showAccounts: return nil
        }
    }
}

/// The accounts list for managing accounts.
struct AccountsListScreen: View {
    // MARK: - Public Variables

    let onOpenForm: (AccountFormDestination) -> Void

    // MARK: - UI Structure

    var body: some View {
        Container.shared.accountsViewsFactory().buildAccountsListView(mode: .management)
            .actionHandler { action in
                guard let action = action as? AccountsActions, let form = AccountFormDestination(action) else { return }
                onOpenForm(form)
            }
    }
}

/// The account form as a sheet, over the tab that shows the accounts list.
struct AccountFormSheet: View {
    // MARK: - Public Variables

    let destination: AccountFormDestination

    // MARK: - UI Structure

    var body: some View {
        BaseNavigationScreen(leadingButtonStyle: .close) { path in
            AccountFormHost(destination: destination, path: path)
        }
        .presentationDetents([.large])
        .trackSheetDismissal(destination == .add ? .addAccount : .editAccount)
    }
}

/// Keeps the first account form the factory builds while the form is on screen, and routes its pickers.
///
/// The view and the context the pickers write to belong to the same form, and the destination closure runs again on
/// every redraw.
struct AccountFormHost: View {
    // MARK: - Constructors

    init(
        destination: AccountFormDestination,
        path: Binding<NavigationPath>
    ) {
        _path = path
        let factory = Container.shared.accountsViewsFactory()
        switch destination {
        case .add:
            title = Strings.Common.addAccount
            _form = State(initialValue: factory.buildAddAccountView())
        case .edit(let id):
            title = Strings.Common.editAccount
            _form = State(initialValue: factory.buildEditAccountView(accountId: id))
        }
    }

    // MARK: - UI Structure

    var body: some View {
        form.view
            .navigationTitle(title)
            .iconPickerFormRouter(
                path: $path,
                isSelectIconAction: { ($0 as? AddAccountActions) == .selectIcon },
                makeRequest: { form.context.iconPickerRequest(recentIconIds: $0) },
                onConfirm: { form.context.setSelectedIcon($0) }
            )
            .navigationDestination(for: AddAccountActions.self) { action in
                switch action {
                case .selectType:
                    typePicker
                case .selectCurrency:
                    currencyPicker
                case .selectIcon:
                    // Never pushed: the icon picker is a sheet.
                    EmptyView()
                }
            }
    }

    private var typePicker: some View {
        Container.shared.accountsViewsFactory()
            .buildAccountTypePickerView(selectedType: form.context.selectedAccountType)
            .actionHandler { action in
                guard case .select(let type) = action as? AccountTypePickerActions else { return }
                form.context.setAccountType(type)
                path.removeLastIfPresent()
            }
    }

    private var currencyPicker: some View {
        CurrencyPickerScreen(purpose: .accountCurrency(selectedCurrencyId: form.context.currencyCode)) { id in
            form.context.setCurrencyCode(id)
            path.removeLastIfPresent()
        }
    }

    // MARK: - Private Variables

    @State private var form: AccountFormViewResult
    @Binding private var path: NavigationPath
    private let title: String
}

/// The currencies; a tap picks one.
struct CurrencyPickerScreen: View {
    // MARK: - Public Variables

    let purpose: CurrencyPickerPurpose
    let onSelect: (String) -> Void

    // MARK: - UI Structure

    var body: some View {
        Container.shared.currenciesViewsFactory().buildCurrencyPickerView(purpose: purpose)
            .actionHandler { action in
                guard case .selectCurrency(let currency) = action as? CurrenciesActions else { return }
                onSelect(currency.id)
            }
    }
}
