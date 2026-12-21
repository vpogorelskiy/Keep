#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation
import TransactionsApi

public struct ObserveTransactionsUseCaseImpl: ObserveTransactionsUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<[Transaction], Never> {
        repository.transactionsPublisher
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
