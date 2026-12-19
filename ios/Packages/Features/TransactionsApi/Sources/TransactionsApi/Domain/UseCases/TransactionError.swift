import Foundation

/// Why ``CreateTransactionUseCase`` or ``UpdateTransactionUseCase`` refused a non-draft transaction.
///
/// The Transactions package supplies the localized messages (`TransactionError: LocalizedError`).
public enum TransactionError: Error {
    case invalidAmount
    case invalidAccount
    case invalidDestinationAccount
}
