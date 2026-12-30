import CategoriesApi
import CoreDomain
import Foundation

/// Use case for deleting a category.
public struct DeleteCategoryUseCaseImpl: DeleteCategoryUseCase {
    // MARK: - Constructors

    public init(repository: CategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    /// Checks if a category has subcategories.
    public func hasSubcategories(id: String) async throws -> Bool {
        let subcategories = try await repository.getSubcategories(parentId: id)
        return !subcategories.isEmpty
    }

    /// Deletes a category and all its subcategories recursively, in one batch.
    public func execute(id: String) async throws {
        let subcategoryIds = try await subcategoryIdsRecursively(parentId: id)
        try await repository.deleteCategories(ids: subcategoryIds + [id])
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository

    // MARK: - Private Methods

    /// Ids of all descendants of `parentId`, children before their parents.
    private func subcategoryIdsRecursively(parentId: String) async throws -> [String] {
        var ids: [String] = []
        for subcategory in try await repository.getSubcategories(parentId: parentId) {
            ids += try await subcategoryIdsRecursively(parentId: subcategory.id)
            ids.append(subcategory.id)
        }
        return ids
    }
}
