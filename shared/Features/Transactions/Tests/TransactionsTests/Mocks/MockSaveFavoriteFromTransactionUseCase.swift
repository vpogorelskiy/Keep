import CoreDomain
import FavoritesApi
import Foundation

final class MockSaveFavoriteFromTransactionUseCase: SaveFavoriteFromTransactionUseCase {
    var calls: [(transaction: Transaction, target: FavoriteSaveTarget)] = []
    var error: Error?

    func execute(
        transaction: Transaction,
        target: FavoriteSaveTarget
    ) async throws {
        if let error { throw error }
        calls.append((transaction, target))
    }
}
