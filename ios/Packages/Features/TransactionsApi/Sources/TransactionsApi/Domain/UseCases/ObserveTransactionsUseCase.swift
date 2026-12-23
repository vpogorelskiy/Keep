import CoreDomain
import Foundation

/// Follows the stored transactions.
public protocol ObserveTransactionsUseCase {
    /// Streams every stored transaction: the current ones first, then all of them again after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled.
    func execute() -> AsyncStream<[Transaction]>
}
