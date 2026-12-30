import Foundation

/// A single create/update/delete step in a batched transaction save.
///
/// `TransactionRepository.performBatch(_:)` consumes a list of these operations and commits
/// them atomically at the storage layer. If any step fails, no changes are persisted.
public enum TransactionBatchOperation: Sendable {
    case create(Transaction)
    case update(Transaction)
    case delete(id: String)
    /// Changes only the category link on an existing row whose link still matches the expected ID.
    ///
    /// Used for category deletion/Undo so stale snapshots never replace newer transaction fields.
    case reassignCategory(id: String, expectedCategoryId: String?, replacementCategoryId: String?)
}
