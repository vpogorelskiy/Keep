import CategoriesApi
import CoreDomain
import CoreUtilities
import Foundation

final class MockObserveCategoriesUseCase: ObserveCategoriesUseCase, @unchecked Sendable {
    let broadcast = ValueBroadcast<[SpendingCategory]>([])

    func execute() -> AsyncStream<[SpendingCategory]> {
        broadcast.updates()
    }

    func send(_ categories: [SpendingCategory]) {
        broadcast.send(categories)
    }
}
