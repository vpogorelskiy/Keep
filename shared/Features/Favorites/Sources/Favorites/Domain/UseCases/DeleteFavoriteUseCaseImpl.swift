import CoreDomain
import FavoritesApi
import Foundation

public struct DeleteFavoriteUseCaseImpl: DeleteFavoriteUseCase {
    // MARK: - Constructors

    public init(repository: FavoriteRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(id: String) async throws {
        try await repository.deleteFavorite(id: id)
    }

    // MARK: - Private Variables

    private let repository: FavoriteRepository
}
