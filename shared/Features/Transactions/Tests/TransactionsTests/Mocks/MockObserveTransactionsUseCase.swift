import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi

@MainActor
final class MockObserveTransactionsUseCaseWrapper {
    private let broadcast = ValueBroadcast<[Transaction]>([])

    var transactions: [Transaction] {
        get { broadcast.value }
        set { broadcast.send(newValue) }
    }

    nonisolated func execute() -> AsyncStream<[Transaction]> {
        broadcast.updates()
    }
}

struct MockObserveTransactionsUseCase: ObserveTransactionsUseCase {
    private let wrapper: MockObserveTransactionsUseCaseWrapper
    
    init(wrapper: MockObserveTransactionsUseCaseWrapper) {
        self.wrapper = wrapper
    }
    
    func execute() -> AsyncStream<[Transaction]> {
        wrapper.execute()
    }
}
