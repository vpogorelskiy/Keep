import CoreDomain
import Foundation
import TransactionsApi

public struct ObserveTransactionsUseCaseImpl: ObserveTransactionsUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AsyncStream<[Transaction]> {
        repository.transactionsUpdates()
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
