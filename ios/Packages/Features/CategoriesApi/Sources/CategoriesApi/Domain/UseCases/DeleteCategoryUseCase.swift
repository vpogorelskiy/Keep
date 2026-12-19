import CoreDomain
import Foundation

/// Deletes a category.
public protocol DeleteCategoryUseCase {
    /// Checks if a category has subcategories.
    func hasSubcategories(id: String) async throws -> Bool

    /// Deletes a category and all its subcategories recursively.
    func execute(id: String) async throws
}
