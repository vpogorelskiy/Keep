import CoreDomain
import Foundation
import TransactionsApi

@MainActor
final class MockRestoreTransactionsUseCase: RestoreTransactionsUseCase {
    var restored: [[Transaction]] = []
    var error: Error?

    func execute(_ transactions: [Transaction]) async throws {
        if let error { throw error }
        restored.append(transactions)
    }
}
