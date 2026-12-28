import CategoriesApi
import CoreDomain
import Foundation

/// Use case for observing categories reactively.
public struct ObserveCategoriesUseCaseImpl: ObserveCategoriesUseCase {
    // MARK: - Constructors

    public init(repository: CategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AsyncStream<[SpendingCategory]> {
        repository.categoriesUpdates()
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository
}
