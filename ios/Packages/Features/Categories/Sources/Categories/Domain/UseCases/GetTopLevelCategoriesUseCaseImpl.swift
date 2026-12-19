import CategoriesApi
import CoreDomain
import Foundation

/// Use case for fetching top-level categories only.
public struct GetTopLevelCategoriesUseCaseImpl: GetTopLevelCategoriesUseCase {
    // MARK: - Constructors

    public init(repository: CategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() async throws -> [SpendingCategory] {
        try await repository.getTopLevelCategories()
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository
}
