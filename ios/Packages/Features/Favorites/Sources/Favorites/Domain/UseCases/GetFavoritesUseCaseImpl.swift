import CoreDomain
import FavoritesApi
import Foundation

public struct GetFavoritesUseCaseImpl: GetFavoritesUseCase {
    // MARK: - Constructors

    public init(repository: FavoriteRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() async throws -> [Favorite] {
        try await repository.getFavorites()
    }

    // MARK: - Private Variables

    private let repository: FavoriteRepository
}
