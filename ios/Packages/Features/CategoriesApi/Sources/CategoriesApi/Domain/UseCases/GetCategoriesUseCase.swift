import CoreDomain
import Foundation

/// Returns every category.
public protocol GetCategoriesUseCase {
    func execute() async throws -> [SpendingCategory]
}
