import CoreDomain
import Foundation

/// Returns the top-level categories only.
public protocol GetTopLevelCategoriesUseCase {
    func execute() async throws -> [SpendingCategory]
}
