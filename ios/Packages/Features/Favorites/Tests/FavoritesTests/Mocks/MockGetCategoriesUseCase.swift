import CoreDomain
import Foundation

protocol GetCategoriesUseCaseProtocol {
    func execute() async throws -> [SpendingCategory]
}

class MockGetCategoriesUseCase: GetCategoriesUseCaseProtocol {
    var categoriesToReturn: [SpendingCategory] = []
    var shouldThrowError = false

    func execute() async throws -> [SpendingCategory] {
        if shouldThrowError { throw TestError.generic }
        return categoriesToReturn
    }
}
