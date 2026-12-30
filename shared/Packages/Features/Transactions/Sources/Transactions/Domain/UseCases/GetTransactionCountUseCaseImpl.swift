import CoreDomain
import Foundation
import TransactionsApi

public struct GetTransactionCountUseCaseImpl: GetTransactionCountUseCase {
    private let repository: TransactionRepository

    public init(repository: TransactionRepository) {
        self.repository = repository
    }

    public func execute() async throws -> Int {
        try await repository.countTransactions()
    }
}
