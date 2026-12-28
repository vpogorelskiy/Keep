import CoreDomain
import Foundation

/// Brings back transactions that were just deleted (Undo).
public protocol RestoreTransactionsUseCase {
    /// Saves `transactions` again in one batch, each under a new id: a deleted id stays deleted in the document.
    ///
    /// Parts of a split keep their `groupId`, so they come back as the same split.
    func execute(_ transactions: [Transaction]) async throws
}
