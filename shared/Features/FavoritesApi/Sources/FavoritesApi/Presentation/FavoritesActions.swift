import CoreDomain
import CoreUI

/// The actions of the favorites list and the Home Favorites section.
public enum FavoritesActions: ViewAction {
    case addTransaction
    case addFavorite
    case tapFavorite(id: String)
    case editFavorite(id: String)
    /// Home: "All favorites" pushes the Favorites screen.
    case showAllFavorites

    public var id: String {
        switch self {
        case .addTransaction:
            return "favorites-addTransaction"
        case .addFavorite:
            return "favorites-addFavorite"
        case .tapFavorite(let id):
            return "favorites-tapFavorite-\(id)"
        case .editFavorite(let id):
            return "favorites-editFavorite-\(id)"
        case .showAllFavorites:
            return "favorites-showAll"
        }
    }
}
