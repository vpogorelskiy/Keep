import AccountsApi
import CoreDomain
import TestSupport

/// Starts with an empty list, as the repositories do.
final class MockObserveAccountsUseCase: ObserveAccountsUseCase, @unchecked Sendable {
    let stream = AsyncStreamStub<[Account]>([])

    func execute() -> AsyncStream<[Account]> {
        stream.makeStream()
    }

    func send(_ values: [Account]) {
        stream.send(values)
    }
}
