import CoreDomain
import Foundation

/// Reads stored transactions.
public protocol GetTransactionsUseCase {
    /// Returns the transactions that match `predicates`.
    func execute(predicates: [TransactionPredicate]) async throws -> [Transaction]

    /// Returns the stored transactions with the given ids.
    ///
    /// The order doesn't follow `ids`; sort the result when the order matters.
    func execute(ids: [String]) async throws -> [Transaction]
}
