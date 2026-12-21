#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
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

    /// Emits the lines whenever they change.
    var budgetLinesPublisher: AnyPublisher<[BudgetLine], Never> { get }

    /// Re-reads storage and re-emits through `budgetLinesPublisher`. Called after bulk data resets.
    func refresh() async
}

public extension BudgetLineRepository {
    func refresh() async {}
}
