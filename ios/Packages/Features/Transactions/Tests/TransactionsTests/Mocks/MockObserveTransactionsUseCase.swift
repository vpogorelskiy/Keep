import Combine
import CoreDomain
import Foundation
import TransactionsApi

@MainActor
final class MockObserveTransactionsUseCaseWrapper {
    private let transactionsSubject = CurrentValueSubject<[Transaction], Never>([])

    var transactions: [Transaction] {
        get { transactionsSubject.value }
        set { transactionsSubject.send(newValue) }
    }

    nonisolated func execute() -> AnyPublisher<[Transaction], Never> {
        transactionsSubject.eraseToAnyPublisher()
    }
}

struct MockObserveTransactionsUseCase: ObserveTransactionsUseCase {
    private let wrapper: MockObserveTransactionsUseCaseWrapper
    
    init(wrapper: MockObserveTransactionsUseCaseWrapper) {
        self.wrapper = wrapper
    }
    
    func execute() -> AnyPublisher<[Transaction], Never> {
        wrapper.execute()
    }
}
