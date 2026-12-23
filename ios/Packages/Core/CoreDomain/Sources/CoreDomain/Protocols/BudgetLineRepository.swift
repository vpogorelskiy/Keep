import Foundation

/// The Space's budget plan (all `BudgetLine`s), stored locally and in the synced document.
public protocol BudgetLineRepository {
    /// Every line of the plan; empty when there is no plan.
    func getBudgetLines() async throws -> [BudgetLine]

    /// Writes `upserts` and deletes `deletedIds` in one store transaction, then in the document
    /// (restore, save batch, delete batch). Ids that were deleted before (tombstoned in the
    /// document) are restored first.
    func saveBudgetLines(
        _ upserts: [BudgetLine],
        deletingIds deletedIds: [String]
    ) async throws

    /// Deletes every line (the whole plan).
    func deleteAllBudgetLines() async throws

    /// Follows the budget lines: the current list first, then the new one after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func budgetLinesUpdates() -> AsyncStream<[BudgetLine]>

    /// Re-reads storage and hands the result to every reader of ``budgetLinesUpdates()``.
    ///
    /// Called after bulk data resets.
    func refresh() async
}

public extension BudgetLineRepository {
    func refresh() async {}
}
