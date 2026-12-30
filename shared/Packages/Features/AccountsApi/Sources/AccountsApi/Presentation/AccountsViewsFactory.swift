import CoreDomain
import CoreUI
import IconPickerApi
import SwiftUI

/// Context for wiring currency selection when the add/edit account form is shown by a router.
public protocol AccountFormContext: AnyObject {
    /// The form's current currency; the currency picker checks it.
    var currencyCode: String { get }
    func setAccountType(_ type: AccountType)
    func setCurrencyCode(_ code: String)
    func setSelectedIcon(_ id: String)
    /// What the icon picker sheet shows for this form; the router supplies the recently used icons.
    func iconPickerRequest(recentIconIds: [String]) -> IconPickerRequest
    var selectedAccountType: AccountType { get }
    var selectedIconId: String { get }
}

/// Result of building the add/edit account form view; carries the view and context for selection callbacks.
public struct AccountFormViewResult {
    public let view: AnyView
    public let context: AccountFormContext

    public init(view: AnyView, context: AccountFormContext) {
        self.view = view
        self.context = context
    }
}

/// Which accounts list the factory builds. The management list and the account picker share one
/// screen; the mode decides what a row tap does and which chrome shows.
public enum AccountsListMode {
    /// The management list (Settings › Manage › Accounts, Home's Balance card).
    ///
    /// A row tap opens the edit form; the net worth card and the Group-by menu show.
    case management
    /// The account picker inside the transaction/favorite forms: a row tap selects the account;
    /// no net worth card and no Group-by menu.
    case selection
}

/// Factory for building Accounts feature views. Used by routers to obtain view instances while keeping action handling in the router.
public protocol AccountsViewsFactory {
    /// Builds the accounts list screen.
    /// - Parameter mode: which list variant to build (the management list or the account picker).
    func buildAccountsListView(mode: AccountsListMode) -> AnyView

    /// Home's Balance section: net worth with Assets and Liabilities in the default currency. Hidden
    /// until the accounts load. Sends `AccountsActions.showAccounts`.
    func buildHomeBalanceCardView() -> AnyView

    /// Builds the add-account form (new account).
    func buildAddAccountView() -> AccountFormViewResult

    /// Builds the edit-account form for an existing account.
    func buildEditAccountView(accountId: String) -> AccountFormViewResult

    /// Builds the account type picker with `selectedType` checked. It sends
    /// `AccountTypePickerActions.select` when the user picks a type.
    func buildAccountTypePickerView(selectedType: AccountType) -> AnyView
}
