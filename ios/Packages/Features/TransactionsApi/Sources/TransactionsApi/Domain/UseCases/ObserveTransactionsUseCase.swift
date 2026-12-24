import CoreDomain
import Foundation

/// Follows the stored transactions.
public protocol ObserveTransactionsUseCase {
    /// Streams the newest transactions (at most 500): the current ones first, then them again after each
    /// change. A reader that needs all of them fetches them itself; this stream is the change signal.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled.
    func execute() -> AsyncStream<[Transaction]>
}
