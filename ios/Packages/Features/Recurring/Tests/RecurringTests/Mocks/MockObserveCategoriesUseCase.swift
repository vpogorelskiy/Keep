import CategoriesApi
import CombineCompat
import CoreDomain
import Foundation

final class MockObserveCategoriesUseCase: ObserveCategoriesUseCase, @unchecked Sendable {
    let subject = CurrentValueSubject<[SpendingCategory], Never>([])

    func execute() -> AnyPublisher<[SpendingCategory], Never> {
        subject.eraseToAnyPublisher()
    }

    func send(_ categories: [SpendingCategory]) {
        subject.send(categories)
    }
}
