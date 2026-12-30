import CoreDomain
import Foundation
import TransactionsApi

@MainActor
final class MockUpdateTransactionUseCase: UpdateTransactionUseCase {
    var updatedTransactions: [Transaction] = []
    var error: Error?

    func execute(transaction: Transaction) async throws {
        if let error { throw error }
        updatedTransactions.append(transaction)
    }
}
