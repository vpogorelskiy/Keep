import Combine
import CoreDomain
import FavoritesApi
import Foundation

public struct ObserveFavoritesUseCaseImpl: ObserveFavoritesUseCase {
    // MARK: - Constructors

    public init(repository: FavoriteRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[Favorite], Never> {
        repository.favoritesPublisher
    }

    // MARK: - Private Variables

    private let repository: FavoriteRepository
}
