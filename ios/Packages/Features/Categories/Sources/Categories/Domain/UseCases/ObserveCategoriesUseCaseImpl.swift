import CategoriesApi
import Combine
import CoreDomain
import CoreUtilities
import Foundation

/// Use case for observing categories reactively.
public struct ObserveCategoriesUseCaseImpl: ObserveCategoriesUseCase {
    // MARK: - Constructors

    public init(repository: CategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[SpendingCategory], Never> {
        // TODO(KEEP-136): return the stream once the view models read it with `for await`.
        AnyPublisher.following { [repository] in repository.categoriesUpdates() }
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository
}
