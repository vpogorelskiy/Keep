import CoreDomain
import FavoritesApi
import Foundation

public struct UpdateFavoritesOrderUseCaseImpl: UpdateFavoritesOrderUseCase {
    // MARK: - Constructors

    public init(repository: FavoriteRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(favorites: [Favorite]) async throws {
        let reordered = favorites.enumerated().map { index, favorite in
            var favorite = favorite
            favorite.order = index
            return favorite
        }
        try await repository.updateFavorites(reordered)
    }

    // MARK: - Private Variables

    private let repository: FavoriteRepository
}
