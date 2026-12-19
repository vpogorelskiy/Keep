import CoreDomain
import Foundation

/// Creates a new category.
public protocol CreateCategoryUseCase {
    func execute(category: SpendingCategory) async throws
}
