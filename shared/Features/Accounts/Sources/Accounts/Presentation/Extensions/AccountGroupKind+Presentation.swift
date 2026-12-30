import Assets

/// Section titles shared by the accounts list and the account type picker.
extension AccountGroupKind {
    // MARK: - Public Variables

    var title: String {
        switch self {
        case .cashAndBank: Strings.Accounts.groupCashAndBank
        case .savingsAndInvestments: Strings.Accounts.groupSavingsAndInvestments
        case .credit: Strings.Accounts.groupCredit
        case .other: Strings.Accounts.groupOther
        }
    }
}
