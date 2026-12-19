import CoreDomain
import FavoritesApi
import Foundation

class MockCreateFavoriteUseCase: CreateFavoriteUseCase {
    var createdFavorites: [Favorite] = []
    var shouldThrowError = false

    func execute(favorite: Favorite) async throws {
        if shouldThrowError { throw TestError.generic }
        createdFavorites.append(favorite)
    }
}
