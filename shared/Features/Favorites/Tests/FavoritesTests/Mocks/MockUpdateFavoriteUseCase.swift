import CoreDomain
import FavoritesApi
import Foundation

final class MockUpdateFavoriteUseCase: UpdateFavoriteUseCase {
    var updatedFavorites: [Favorite] = []
    var shouldThrowError = false

    func execute(favorite: Favorite) async throws {
        if shouldThrowError { throw TestError.generic }
        updatedFavorites.append(favorite)
    }
}
