import CoreDomain
import Foundation
import CategoriesApi

final class MockGetSubcategoriesUseCase: GetSubcategoriesUseCase {
    var subcategoriesByParent: [String: [SpendingCategory]] = [:]

    func execute(parentId: String) async throws -> [SpendingCategory] {
        subcategoriesByParent[parentId] ?? []
    }
}
