import CoreDomain
import Foundation

/// Creates transactions.
public protocol CreateTransactionUseCase {
    /// Saves `transaction` as a new transaction.
    ///
    /// A draft may hold a zero amount or no account. Any other transaction is validated first.
    ///
    /// - Throws: ``TransactionError`` when a non-draft transaction is invalid.
    func execute(transaction: Transaction) async throws
}
