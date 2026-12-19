import CoreDomain
import Foundation

/// Saves the parts of a split atomically.
///
/// A split is its parts, which share a `groupId`; no record exists for the split itself (ADR 0067).
/// Every create, update and delete is committed in one store transaction, so a failure leaves the
/// store unchanged.
public protocol SaveGroupTransactionUseCase {
    /// Saves `parts` as the split `groupId`.
    ///
    /// Every part is saved with `groupId`, whatever it carried, and every part is validated before the
    /// batch is submitted.
    /// - When `isEditing` is `false`, every part is created.
    /// - When `isEditing` is `true`, stored parts of `groupId` that are no longer in `parts` are
    ///   deleted, parts whose id is stored are updated, and the others are created.
    ///
    /// - Throws: ``TransactionError`` when a part is invalid, or a storage error. Nothing is committed
    ///   in either case.
    func execute(
        groupId: String,
        parts: [Transaction],
        isEditing: Bool
    ) async throws
}
