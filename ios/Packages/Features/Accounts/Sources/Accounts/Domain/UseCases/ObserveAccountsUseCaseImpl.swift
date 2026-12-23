import AccountsApi
import Combine
import CoreDomain
import Foundation

/// Use case for observing accounts reactively.
public struct ObserveAccountsUseCaseImpl: ObserveAccountsUseCase {
    // MARK: - Constructors

    public init(repository: AccountRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[Account], Never> {
        repository.accountsPublisher
    }

    // MARK: - Private Variables

    private let repository: AccountRepository
}
