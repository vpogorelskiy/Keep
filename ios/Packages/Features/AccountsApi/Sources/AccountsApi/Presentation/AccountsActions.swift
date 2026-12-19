import CoreUI

/// The actions of the accounts list.
public enum AccountsActions: ViewAction {
    case addAccount
    case selectAccount(id: String)
    case editAccount(id: String)
    /// Home's Balance card: push the Accounts list.
    case showAccounts

    public var id: String {
        switch self {
        case .selectAccount(let id): return "accountSelect-\(id)"
        case .editAccount(let id): return "accountEdit-\(id)"
        case .addAccount: return "account-add"
        case .showAccounts: return "accounts-show"
        }
    }
}
