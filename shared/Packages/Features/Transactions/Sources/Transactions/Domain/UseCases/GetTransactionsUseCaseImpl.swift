import CoreDomain
import Foundation
import TransactionsApi

public struct GetTransactionsUseCaseImpl: GetTransactionsUseCase {
    private let repository: TransactionRepository

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    public func execute(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        try await repository.getTransactions(predicates: predicates)
    }

    public func execute(ids: [String]) async throws -> [Transaction] {
        try await repository.getTransactions(ids: ids)
    }
}
