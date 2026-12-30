import CoreDomain
import Foundation

/// Updates an existing category.
public protocol UpdateCategoryUseCase {
    func execute(category: SpendingCategory) async throws
}
