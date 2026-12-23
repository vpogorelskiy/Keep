import CoreDomain
import CoreUtilities
import Foundation
import GRDB

/// Drafts from the local store, which is the only place they are kept.
///
/// Drafts are personal and temporary. They are never written to the shared document, so there is no
/// `SyncWriteGate` and they can be saved while the document is closed. Hydration and rebuilds don't touch
/// them (ADR 0037).
public final class DraftRepositorySQLiteImpl: DraftRepository {
    // MARK: - Constructors

    public init(store: LocalStore) {
        self.store = store
        drafts = ObservedQuery(
            store: store,
            initial: nil,
            tables: [DraftRecord.databaseTableName]
        ) { db in try Self.fetchReadableDrafts(db) }
    }

    // MARK: - Public Methods

    /// Starts with the first read, never with an empty list before it.
    ///
    /// The app icon's badge counts these drafts, and a placeholder `[]` would clear it for a moment at
    /// every launch (ADR 0069).
    public func draftsUpdates() -> AsyncStream<[TransactionDraft]> {
        let reads = drafts.updates()
        return AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let reading = Task {
                for await drafts in reads {
                    if let drafts {
                        continuation.yield(drafts)
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in reading.cancel() }
        }
    }

    /// Every draft, oldest first. A row that can't be read at all (corrupt data) is logged with what
    /// was said and removed, so it can't hide in the store; field changes don't make rows unreadable
    /// (`DraftTransactionSnapshot`).
    public func getDrafts() async throws -> [TransactionDraft] {
        let result = try await store.writer.read { db in try Self.readDrafts(in: db) }
        guard !result.unreadable.isEmpty else { return result.readable }
        for (row, error) in result.unreadable {
            // The dictation isn't logged: it's the user's own words.
            Logger.shared.error("[DraftRepository] Removing unreadable draft \(row.id): \(error)")
        }
        let ids = result.unreadable.map(\.row.id)
        _ = try await store.writer.write { db in try DraftRecord.deleteAll(db, keys: ids) }
        return result.readable
    }

    public func getDraft(id: String) async throws -> TransactionDraft? {
        try await store.writer.read { db in try DraftRecord.fetchOne(db, key: id)?.toDomain() }
    }

    /// Inserts the draft, or overwrites the row with the same id in place.
    public func saveDraft(_ draft: TransactionDraft) async throws {
        let record = try DraftRecord.from(draft)
        try await store.writer.write { db in
            if try DraftRecord.exists(db, key: record.id) {
                try Self.updateContent(of: record, in: db)
            } else {
                try record.insert(db)
            }
        }
        await drafts.reload()
    }

    /// Overwrites the draft only while it still waits for interpretation. Returns `false` when the
    /// user has deleted or confirmed it meanwhile, or it was already filled in: nothing is written.
    public func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool {
        let record = try DraftRecord.from(draft)
        let updated = try await store.writer.write { db in
            guard let existing = try DraftRecord.fetchOne(db, key: record.id),
                  existing.pendingInterpretation != nil
            else { return false }
            try Self.updateContent(of: record, in: db)
            return true
        }
        if updated { await drafts.reload() }
        return updated
    }

    public func deleteDraft(id: String) async throws {
        _ = try await store.writer.write { db in try DraftRecord.deleteOne(db, key: id) }
        await drafts.reload()
    }

    public func deleteDrafts(recurringRuleId: String) async throws {
        let deleted = try await store.writer.write { db in
            try DraftRecord.filter(DraftRecord.Columns.recurringRuleId == recurringRuleId).deleteAll(db)
        }
        Logger.shared.info("[DraftRepository] Deleted \(deleted) drafts of recurring rule \(recurringRuleId)")
        await drafts.reload()
    }

    public func deleteAllDrafts() async throws {
        _ = try await store.writer.write { db in try DraftRecord.deleteAll(db) }
        await drafts.reload()
    }

    // MARK: - Private Variables

    private let store: LocalStore
    /// `nil` until the first read.
    private let drafts: ObservedQuery<[TransactionDraft]?>
}

// MARK: - Private Methods

private extension DraftRepositorySQLiteImpl {
    /// Overwrites what a draft says, keeping when it was created.
    static func updateContent(of record: DraftRecord, in db: Database) throws {
        try record.update(db, columns: [
            DraftRecord.Columns.transactionData,
            DraftRecord.Columns.spokenText,
            DraftRecord.Columns.pendingInterpretation,
            DraftRecord.Columns.recurringRuleId,
            DraftRecord.Columns.occurrenceDay,
            DraftRecord.Columns.walletMerchant,
            DraftRecord.Columns.walletCard
        ])
    }

    /// What the stream shows: the drafts that can be read.
    @Sendable
    static func fetchReadableDrafts(_ db: Database) throws -> [TransactionDraft] {
        try readDrafts(in: db).readable
    }

    /// Returns the drafts that can be read, oldest first, and the rows that can't, with the reason.
    ///
    /// Rows with the same time stay in the order they were added. The streamed list skips the unreadable
    /// rows, and ``getDrafts()`` removes them.
    static func readDrafts(in db: Database) throws -> (readable: [TransactionDraft], unreadable: [(row: DraftRecord, error: Error)]) {
        var readable: [TransactionDraft] = []
        var unreadable: [(row: DraftRecord, error: Error)] = []
        for row in try DraftRecord.order(DraftRecord.Columns.createdAt, Column.rowID).fetchAll(db) {
            do {
                readable.append(try row.toDomain())
            } catch {
                unreadable.append((row, error))
            }
        }
        return (readable, unreadable)
    }
}
