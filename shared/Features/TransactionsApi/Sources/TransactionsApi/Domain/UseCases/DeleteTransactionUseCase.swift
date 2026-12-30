import Foundation

/// Deletes transactions: one, or every part of a split.
public protocol DeleteTransactionUseCase {
    /// Deletes one transaction; a split part deletes only that part (the split keeps the others).
    func execute(id: String) async throws
    /// Deletes every part of the split `groupId` in one batch (ADR 0067).
    func execute(groupId: String) async throws
}
