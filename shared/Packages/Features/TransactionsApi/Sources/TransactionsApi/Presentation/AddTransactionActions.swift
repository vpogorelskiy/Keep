import CoreDomain
import CoreUI

/// Sent by the split button.
///
/// The router calls ``TransactionFormContext/beginSplit()``; the action is never pushed on the path.
public enum SplitTransactionActions: ViewAction {
    case requestSplit

    public var id: String { "transactionRequestSplit" }
}

/// Navigation requests of the transaction form: pick a category or an account.
public enum AddTransactionActions: ViewAction {
    case selectCategory(categoryType: CategoryType)
    case selectFromAccount
    case selectToAccount

    public var id: String {
        switch self {
        case .selectCategory(let categoryType):
            return "transactionSelectCategory.\(categoryType.rawValue)"
        case .selectFromAccount:
            return "transactionSelectFromAccount"
        case .selectToAccount:
            return "transactionSelectToAccount"
        }
    }
}
