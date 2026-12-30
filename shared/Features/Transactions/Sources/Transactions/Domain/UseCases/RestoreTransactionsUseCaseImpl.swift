import CoreDomain
import Foundation
import TransactionsApi

public struct RestoreTransactionsUseCaseImpl: RestoreTransactionsUseCase {
    // MARK: - Constructors

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(_ transactions: [Transaction]) async throws {
        guard !transactions.isEmpty else { return }
        try await repository.performBatch(transactions.map { .create($0.withId(UUID().uuidString)) })
    }

    // MARK: - Private Variables

    private let repository: TransactionRepository
}
