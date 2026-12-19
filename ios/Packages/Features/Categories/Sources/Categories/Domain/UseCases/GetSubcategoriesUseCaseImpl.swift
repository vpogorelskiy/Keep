import CategoriesApi
import CoreDomain
import Foundation

/// Use case for fetching subcategories of a parent category.
public struct GetSubcategoriesUseCaseImpl: GetSubcategoriesUseCase {
    // MARK: - Constructors

    public init(repository: CategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(parentId: String) async throws -> [SpendingCategory] {
        try await repository.getSubcategories(parentId: parentId)
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository
}
