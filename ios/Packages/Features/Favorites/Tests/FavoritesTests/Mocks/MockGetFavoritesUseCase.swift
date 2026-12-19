import CoreDomain
import FavoritesApi
import Foundation

class MockGetFavoritesUseCase: GetFavoritesUseCase {
    var favoritesToReturn: [Favorite] = []
    var shouldThrowError = false

    func execute() async throws -> [Favorite] {
        if shouldThrowError { throw TestError.generic }
        return favoritesToReturn
    }
}
