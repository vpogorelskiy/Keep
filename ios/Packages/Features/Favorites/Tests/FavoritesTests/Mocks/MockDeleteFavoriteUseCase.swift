import FavoritesApi
import Foundation

class MockDeleteFavoriteUseCase: DeleteFavoriteUseCase {
    var deletedIds: [String] = []
    var shouldThrowError = false

    func execute(id: String) async throws {
        if shouldThrowError { throw TestError.generic }
        deletedIds.append(id)
    }
}
