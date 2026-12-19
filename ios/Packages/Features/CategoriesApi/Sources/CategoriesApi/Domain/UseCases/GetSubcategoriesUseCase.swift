import CoreDomain
import Foundation

/// Returns the subcategories of a parent category.
public protocol GetSubcategoriesUseCase {
    func execute(parentId: String) async throws -> [SpendingCategory]
}
