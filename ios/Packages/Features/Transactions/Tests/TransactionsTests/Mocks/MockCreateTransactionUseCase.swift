import CoreDomain
import Foundation
import TransactionsApi

@MainActor
final class MockCreateTransactionUseCase: CreateTransactionUseCase {
    var createdTransactions: [Transaction] = []
    var error: Error?

    nonisolated func execute(transaction: Transaction) async throws {
        try await MainActor.run {
            if let error { throw error }
            createdTransactions.append(transaction)
        }
    }
}
