import CategoriesApi
import CoreDomain
import Foundation

final class MockGetCategoriesUseCase: GetCategoriesUseCase {
    var categories: [SpendingCategory] = []
    var error: Error?

    func execute() async throws -> [SpendingCategory] {
        if let error = error { throw error }
        return categories
    }
}
