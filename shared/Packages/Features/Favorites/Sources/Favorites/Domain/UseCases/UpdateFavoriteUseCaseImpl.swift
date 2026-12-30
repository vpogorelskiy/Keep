import CoreDomain
import FavoritesApi

public struct UpdateFavoriteUseCaseImpl: UpdateFavoriteUseCase {
    public init(repository: FavoriteRepository) {
        self.repository = repository
    }

    public func execute(favorite: Favorite) async throws {
        guard !favorite.accountId.isEmpty else {
            throw FavoriteError.invalidAccount
        }

        // Transfers have no category; every other type needs one.
        if favorite.type != .transfer, favorite.categoryId?.isEmpty ?? true {
            throw FavoriteError.invalidCategory
        }

        try await repository.updateFavorite(favorite)
    }

    private let repository: FavoriteRepository
}
