import CategoriesApi
import CoreDomain
import Foundation

/// Use case for creating a new category.
public struct CreateCategoryUseCaseImpl: CreateCategoryUseCase {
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
            let parent = try await repository.getCategory(id: parentId)
            guard parent != nil else {
                throw CategoryError.parentNotFound
            }
        }

        try await repository.createCategory(category)
    }

    // MARK: - Private Variables

    private let repository: CategoryRepository
}
