import CoreDomain
import Foundation
import CategoriesApi

final class MockGetCategoriesUseCase: GetCategoriesUseCase {
    var categoriesToReturn: [SpendingCategory] = []

    func execute() async throws -> [SpendingCategory] {
        categoriesToReturn
    }
}
