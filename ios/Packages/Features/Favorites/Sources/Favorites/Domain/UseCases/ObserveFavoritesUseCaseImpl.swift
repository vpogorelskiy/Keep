import Combine
import CoreDomain
import CoreUtilities
import FavoritesApi
import Foundation

public struct ObserveFavoritesUseCaseImpl: ObserveFavoritesUseCase {
    // MARK: - Constructors

    public init(repository: FavoriteRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[Favorite], Never> {
        // TODO(KEEP-135): return the stream once the view models read it with `for await`.
        AnyPublisher.following { [repository] in repository.favoritesUpdates() }
    }

    // MARK: - Private Variables

    private let repository: FavoriteRepository
}
