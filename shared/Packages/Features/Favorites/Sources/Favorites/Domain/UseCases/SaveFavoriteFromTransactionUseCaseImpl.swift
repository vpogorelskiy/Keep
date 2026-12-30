import CoreDomain
import CoreUtilities
import FavoritesApi
import Foundation

struct SaveFavoriteFromTransactionUseCaseImpl: SaveFavoriteFromTransactionUseCase {
    // MARK: - Constructors

    init(repository: FavoriteRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    func execute(
        transaction: Transaction,
        target: FavoriteSaveTarget
    ) async throws {
        switch target {
        case .existing(let id):
            try await update(favoriteId: id, from: transaction)
        case .new(let name):
            try await create(name: name, from: transaction)
        }
    }

    // MARK: - Private Variables

    private let repository: FavoriteRepository
}

// MARK: - Private Methods

private extension SaveFavoriteFromTransactionUseCaseImpl {
    func update(
        favoriteId: String,
        from transaction: Transaction
    ) async throws {
        guard var favorite = try await repository.getFavorite(id: favoriteId) else {
            // Deleted meanwhile (e.g. on another device): the user's choice is gone, so don't recreate it.
            Logger.shared.info("Favorite \(favoriteId) not found; the transaction's favorite isn't saved")
            return
        }
        guard favorite.applyPrefill(from: transaction) else {
            Logger.shared.info("Transaction \(transaction.id) can't prefill favorite \(favoriteId); not saved")
            return
        }
        try await repository.updateFavorite(favorite)
    }

    func create(
        name: String,
        from transaction: Transaction
    ) async throws {
        let order = (try await repository.getFavorites().map(\.order).max() ?? -1) + 1
        guard let favorite = Favorite(transaction: transaction, name: name, order: order) else {
            Logger.shared.info("Transaction \(transaction.id) can't prefill a new favorite; not saved")
            return
        }
        try await repository.createFavorite(favorite)
    }
}
