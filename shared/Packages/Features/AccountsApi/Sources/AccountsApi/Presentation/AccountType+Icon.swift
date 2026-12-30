import CoreDomain

/// Each account type's catalogue icon. Public so other features (the recurring rule form) show an
/// account without an icon of its own the way the Accounts tab does.
public extension AccountType {
    // MARK: - Public Variables

    /// The catalogue icon of the account type.
    ///
    /// It is shown in the type picker, preselected for a new account of this type, and shown for an account
    /// without an icon of its own. `AccountTypeIconTests` checks each id is in the catalogue.
    var iconId: String {
        switch self {
        case .cash: Constants.cashIcon
        case .bankAccount: Constants.bankAccountIcon
        case .savings: Constants.savingsIcon
        case .eWallet: Constants.eWalletIcon
        case .creditCard: Constants.creditCardIcon
        case .loan: Constants.loanIcon
        case .investment: Constants.investmentIcon
        case .other: Constants.otherIcon
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let cashIcon = "banknotes"
        static let bankAccountIcon = "bank"
        static let savingsIcon = "money-box"
        static let eWalletIcon = "wallet"
        static let creditCardIcon = "card-teal"
        static let loanIcon = "loan"
        static let investmentIcon = "growing-money"
        static let otherIcon = "folder"
    }
}
