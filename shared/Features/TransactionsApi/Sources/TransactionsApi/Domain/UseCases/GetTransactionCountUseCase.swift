import Foundation

/// Counts the stored transactions.
public protocol GetTransactionCountUseCase {
    /// Returns the number of stored transactions without loading them.
    ///
    /// Prefer it to fetching every transaction just to read `count`.
    func execute() async throws -> Int
}
