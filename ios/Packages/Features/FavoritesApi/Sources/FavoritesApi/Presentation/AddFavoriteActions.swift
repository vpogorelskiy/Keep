import CoreUI

/// The pickers the favorite form opens.
public enum AddFavoriteActions: ViewAction {
    case selectCategory
    case selectFromAccount
    case selectToAccount

    public var id: String {
        switch self {
        case .selectCategory:
            return "favoriteSelectCategory"
        case .selectFromAccount:
            return "favoriteSelectFromAccount"
        case .selectToAccount:
            return "favoriteSelectToAccount"
        }
    }
}
