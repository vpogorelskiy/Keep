import CategoriesApi
import CoreDomain
import Foundation

/// Use case for updating an existing category.
public struct UpdateCategoryUseCaseImpl: UpdateCategoryUseCase {
    // MARK: - Constructors

    public init(repository: CategoryRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(category: SpendingCategory) async throws {
        let trimmedName = category.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            throw CategoryError.invalidName
        }

        if let parentId = category.parentCategoryId {
            guard parentId != category.id else {
                throw CategoryError.circularReference
            }
            let parent = try await repository.getCategory(id: parentId)
            guard parent != nil else {
                throw CategoryError.parentNotFound
            }
            // A parent can't be a descendant of the category.
            if try await isDescendant(categoryId: parentId, of: category.id) {
                throw CategoryError.circularReference
            }
        }

        try await repository.updateCategory(category)
    }

    /// Checks if a category is a descendant of another category.
    private func isDescendant(categoryId: String, of ancestorId: String) async throws -> Bool {
        let subcategories = try await repository.getSubcategories(parentId: ancestorId)
        for sub in subcategories {
            if sub.id == categoryId {
                return true
            }
            if try await isDescendant(categoryId: categoryId, of: sub.id) {
                return true
            }
        }
        return false
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository
}
