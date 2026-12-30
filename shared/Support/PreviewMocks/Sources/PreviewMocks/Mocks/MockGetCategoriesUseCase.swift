#if DEBUG
import CategoriesApi
import CoreDomain
import Foundation

public final class MockGetCategoriesUseCase: GetCategoriesUseCase {
    public var categories: [SpendingCategory]
    public var error: Error?

    public init(categories: [SpendingCategory] = [], error: Error? = nil) {
        self.categories = categories
        self.error = error
    }

    public func execute() async throws -> [SpendingCategory] {
        if let error { throw error }
        return categories
    }
}
#endif
