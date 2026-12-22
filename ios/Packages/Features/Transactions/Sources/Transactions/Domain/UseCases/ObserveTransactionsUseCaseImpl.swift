import Combine
import CoreDomain
import CoreUtilities
import Foundation
import TransactionsApi

public struct ObserveTransactionsUseCaseImpl: ObserveTransactionsUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[Transaction], Never> {
        // TODO(KEEP-134): return the stream once the view models read it with `for await`.
        AnyPublisher.following { [repository] in repository.transactionsUpdates() }
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
