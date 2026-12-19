import AccountsApi
import Combine
import CoreDomain
import Foundation

final class MockObserveAccountsUseCase: ObserveAccountsUseCase, @unchecked Sendable {
    let subject = CurrentValueSubject<[Account], Never>([])

    func execute() -> AnyPublisher<[Account], Never> {
        subject.eraseToAnyPublisher()
    }

    func send(_ accounts: [Account]) {
        subject.send(accounts)
    }
}
