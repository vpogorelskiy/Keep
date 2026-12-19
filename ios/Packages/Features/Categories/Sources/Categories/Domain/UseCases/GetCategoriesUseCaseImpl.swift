import CategoriesApi
import CoreDomain
import Foundation

/// Use case for fetching all categories.
public struct GetCategoriesUseCaseImpl: GetCategoriesUseCase {
    // MARK: - Constructors

    public init(repository: CategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() async throws -> [SpendingCategory] {
        try await repository.getCategories()
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository
}
