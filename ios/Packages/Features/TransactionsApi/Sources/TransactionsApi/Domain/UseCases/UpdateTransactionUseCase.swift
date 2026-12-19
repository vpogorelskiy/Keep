import CoreDomain
import Foundation

/// Updates stored transactions.
public protocol UpdateTransactionUseCase {
    /// Replaces the stored transaction that has the same id with `transaction`.
    ///
    /// - Throws: ``TransactionError`` when a non-draft transaction is invalid.
    func execute(transaction: Transaction) async throws
}
