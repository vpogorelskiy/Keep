import Assets
import CoreDomain

/// How each account type is shown: its name and what it covers (its catalogue icon, `iconId`, is in
/// AccountsApi).
extension AccountType {
    // MARK: - Public Variables

    var displayName: String {
        Strings.Accounts.accountTypeName(self)
    }

    var typeDescription: String {
        Strings.Accounts.accountTypeDescription(self)
    }
}
