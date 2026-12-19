import CoreUI
import Foundation

/// Navigation requests of the Transactions list, each naming the transaction or draft it is about.
public enum TransactionsNavigationActions: ViewAction, Hashable {
    case editTransaction(id: String)
    case editGroupTransaction(id: String)
    case editDraft(id: String)
    case addFavorite(transactionId: String)
    case copyTransaction(id: String)

    public var id: String {
        switch self {
        case .editTransaction(let id): return "transactionEdit-\(id)"
        case .editGroupTransaction(let id): return "transactionEditGroup-\(id)"
        case .editDraft(let id): return "transactionEditDraft-\(id)"
        case .addFavorite(let id): return "transactionAddFavorite-\(id)"
        case .copyTransaction(let id): return "transactionCopy-\(id)"
        }
    }
}
