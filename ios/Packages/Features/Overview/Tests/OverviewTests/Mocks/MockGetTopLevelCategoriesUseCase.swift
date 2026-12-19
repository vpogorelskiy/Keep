import CoreDomain
import Foundation
import CategoriesApi

final class MockGetTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase {
    var categoriesToReturn: [SpendingCategory] = []

    func execute() async throws -> [SpendingCategory] {
        categoriesToReturn
    }
}
