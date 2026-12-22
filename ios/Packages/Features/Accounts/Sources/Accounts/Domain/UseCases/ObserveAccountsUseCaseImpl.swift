import AccountsApi
import Combine
import CoreDomain
import CoreUtilities
import Foundation

/// Use case for observing accounts reactively.
public struct ObserveAccountsUseCaseImpl: ObserveAccountsUseCase {
    // MARK: - Constructors

    public init(repository: AccountRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[Account], Never> {
        // TODO(KEEP-135): return the stream once the view models read it with `for await`.
        AnyPublisher.following { [repository] in repository.accountsUpdates() }
    }

    // MARK: - Private Variables

    private let repository: AccountRepository
}
