import CoreDomain
import Foundation

/// Saves a new order of the favorites.
public protocol UpdateFavoritesOrderUseCase {
    func execute(favorites: [Favorite]) async throws
}
