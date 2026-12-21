import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import CoreUtilities
import Foundation
import GRDB
import StorageApi

/// The budget plan's lines from the local store.
///
/// Writes go to the store, then to the document, through `SyncWriteGate`.
///
/// Analytics: one event per call, for the plan rather than per line. `entityCreated` when a save starts a
/// plan (the store had no lines), `entityUpdated` for any other save, `entityDeleted` when the whole plan
/// is deleted.
public final class BudgetLineRepositorySQLiteImpl: BudgetLineRepository {
    // MARK: - Public Variables

    public var budgetLinesPublisher: AnyPublisher<[BudgetLine], Never> {
        lines.publisher
    }

    // MARK: - Constructors

    public init(
        store: LocalStore,
        automergeStorage: SyncableStorageProtocol,
        analytics: any AnalyticsService,
        writeGate: SyncWriteGate = SyncWriteGate()
    ) {
        self.store = store
        self.automergeStorage = automergeStorage
        self.analytics = analytics
        self.writeGate = writeGate
        lines = ObservedQuery(
            store: store,
            initial: [],
            tables: [BudgetLineRecord.databaseTableName],
            fetch: BudgetLineRecord.fetchLines
        )
    }

    // MARK: - Public Methods

    public func getBudgetLines() async throws -> [BudgetLine] {
        try await store.writer.read(BudgetLineRecord.fetchLines)
    }

    public func saveBudgetLines(
        _ upserts: [BudgetLine],
        deletingIds deletedIds: [String]
    ) async throws {
        guard !upserts.isEmpty || !deletedIds.isEmpty else { return }
        try await writeGate.write {
            let startedPlan = try await store.writer.write { db -> Bool in
                let wasEmpty = try BudgetLineRecord.fetchCount(db) == 0
                for line in upserts {
                    try BudgetLineRecord.from(line).upsert(db)
                }
                _ = try BudgetLineRecord.deleteAll(db, keys: deletedIds)
                return wasEmpty && !upserts.isEmpty
            }
            await lines.reload()
            // Tombstones first: the document drops writes to a deleted id, and a line set again after
            // its removal keeps its deterministic id. Ids that were never deleted are ignored.
            try await automergeStorage.restoreDeleted(ids: upserts.map(\.id), type: BudgetLine.self)
            for try await _ in automergeStorage.saveBatch(upserts.map { ($0, $0.id) }) {}
            try await automergeStorage.deleteBatch(ids: deletedIds, type: BudgetLine.self)
            Logger.shared.info("Saved \(upserts.count) budget lines, deleted \(deletedIds.count)")
            analytics.track(startedPlan ? .entityCreated(.budgetLine) : .entityUpdated(.budgetLine))
        }
    }

    public func deleteAllBudgetLines() async throws {
        try await writeGate.write {
            let ids = try await store.writer.write { db -> [String] in
                let ids = try BudgetLineRecord.select(BudgetLineRecord.Columns.id, as: String.self).fetchAll(db)
                _ = try BudgetLineRecord.deleteAll(db)
                return ids
            }
            guard !ids.isEmpty else {
                Logger.shared.info("No budget lines to delete")
                return
            }
            await lines.reload()
            try await automergeStorage.deleteBatch(ids: ids, type: BudgetLine.self)
            Logger.shared.info("Deleted the budget plan (\(ids.count) lines)")
            analytics.track(.entityDeleted(.budgetLine))
        }
    }

    public func refresh() async {
        await lines.reload()
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let analytics: any AnalyticsService
    private let writeGate: SyncWriteGate
    private let lines: ObservedQuery<[BudgetLine]>
}
