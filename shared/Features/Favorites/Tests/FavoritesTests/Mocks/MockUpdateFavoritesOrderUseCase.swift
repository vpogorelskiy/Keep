import CoreDomain
import FavoritesApi
import Foundation

class MockUpdateFavoritesOrderUseCase: UpdateFavoritesOrderUseCase {
    var updatedFavorites: [[Favorite]] = []
    var shouldThrowError = false

    func execute(favorites: [Favorite]) async throws {
        if shouldThrowError { throw TestError.generic }
        updatedFavorites.append(favorites)
    }
}
