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

/// Recurring rules in two tables, one per scope:
/// - **shared** rules in `recurring_rule`, a mirror of the document's `RecurringRule` collection:
///   store write, publisher reload, then the document, through `SyncWriteGate`, like other synced
///   entities. A rebuild replaces the table from the document.
/// - **private** rules in `recurring_rule_local`: this device only, no gate (they can be written while
///   the document is closed), never in the document, kept by rebuilds.
///
/// A rule moving between scopes keeps its id. While it moves, the row is briefly in both tables (or
/// stays there after a failure halfway); reads then show the shared row.
public final class RecurringRuleRepositorySQLiteImpl: RecurringRuleRepository {
    // MARK: - Public Variables

    public var rulesPublisher: AnyPublisher<[RecurringRule], Never> {
        rules.publisher
    }

    // MARK: - Constructors

    public init(
        store: LocalStore,
        automergeStorage: SyncableStorageProtocol,
        writeGate: SyncWriteGate = SyncWriteGate()
    ) {
        self.store = store
        self.automergeStorage = automergeStorage
        self.writeGate = writeGate
        rules = ObservedQuery(
            store: store,
            initial: [],
            tables: RecurringRuleRecord.Table.allCases.map(\.rawValue),
            fetch: Self.fetchRules
        )
    }

    // MARK: - Public Methods

    public func getRules() async throws -> [RecurringRule] {
        try await store.writer.read(Self.fetchRules)
    }

    public func getRule(id: String) async throws -> RecurringRule? {
        try await store.writer.read { db in try Self.fetchRule(id: id, in: db) }
    }

    /// Saves the rule with its tags normalized (`TagName`), like every other tag a writer stores.
    public func saveRule(_ rule: RecurringRule) async throws {
        try rule.validate()
        var rule = rule
        rule.tags = TagName.normalized(rule.tags)
        switch rule.scope {
        case .shared:
            try await saveShared(rule)
        case .private:
            try await savePrivate(rule)
        }
    }

    public func deleteRule(id: String) async throws {
        let isShared = try await store.writer.read { db in try RecurringRuleRecord.exists(db, table: .shared, id: id) }
        guard isShared else {
            let deleted = try await store.writer.write { db in try RecurringRuleRecord.delete(db, table: .private, ids: [id]) }
            await rules.reload()
            Logger.shared.info("[RecurringRuleRepository] Deleted private rule \(id) (rows: \(deleted))")
            return
        }
        try await writeGate.write {
            // A row left in both tables by an interrupted move goes too.
            try await store.writer.write { db in
                for table in RecurringRuleRecord.Table.allCases {
                    try RecurringRuleRecord.delete(db, table: table, ids: [id])
                }
            }
            await rules.reload()
            try await automergeStorage.delete(id: id, type: RecurringRule.self)
            Logger.shared.info("[RecurringRuleRepository] Deleted shared rule \(id)")
        }
    }

    public func addSkippedDay(
        _ day: CalendarDay,
        toRuleId id: String
    ) async throws {
        let isShared = try await store.writer.read { db in try RecurringRuleRecord.exists(db, table: .shared, id: id) }
        guard isShared else {
            if try await store.writer.write({ db in try Self.addSkippedDay(day, toRuleId: id, in: .private, db) }) != nil {
                await rules.reload()
            }
            return
        }
        try await writeGate.write {
            // Read and written in one store transaction, so two skips at once both stay.
            guard let updated = try await store.writer.write({ db in
                try Self.addSkippedDay(day, toRuleId: id, in: .shared, db)
            }) else { return }
            await rules.reload()
            try await automergeStorage.save(updated, id: updated.id)
        }
    }

    public func deleteAllPrivateRules() async throws {
        let deleted = try await store.writer.write { db in try RecurringRuleRecord.deleteAll(db, table: .private) }
        await rules.reload()
        Logger.shared.info("[RecurringRuleRepository] Deleted \(deleted) private rules")
    }

    @discardableResult
    public func deleteLeftoverPrivateCopies() async throws -> [String] {
        let removed = try await store.writer.write { db in
            let ids = try String.fetchAll(
                db,
                sql: """
                SELECT id FROM \(RecurringRuleRecord.Table.private.sql)
                WHERE id IN (SELECT id FROM \(RecurringRuleRecord.Table.shared.sql))
                """
            )
            try RecurringRuleRecord.delete(db, table: .private, ids: ids)
            return ids
        }
        guard !removed.isEmpty else { return [] }
        await rules.reload()
        Logger.shared.info("[RecurringRuleRepository] Removed the private copy of shared rules \(removed)")
        return removed
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let writeGate: SyncWriteGate
    private let rules: ObservedQuery<[RecurringRule]>
}

// MARK: - Private Methods

private extension RecurringRuleRepositorySQLiteImpl {
    /// Writes a shared rule. One that was private is written to the document after its tombstone (left
    /// by an earlier move to private) is removed, since the document drops writes to a tombstoned id;
    /// its private row is removed only once the document has it, so a failed document write leaves
    /// it private (the rebuild that follows drops the shared row).
    func saveShared(_ rule: RecurringRule) async throws {
        try await writeGate.write {
            let wasPrivate = try await store.writer.write { db in
                try RecurringRuleRecord(rule).upsert(into: .shared, db)
                return try RecurringRuleRecord.exists(db, table: .private, id: rule.id)
            }
            await rules.reload()
            if wasPrivate {
                try await automergeStorage.restoreDeleted(ids: [rule.id], type: RecurringRule.self)
            }
            try await automergeStorage.save(rule, id: rule.id)
            if wasPrivate {
                _ = try await store.writer.write { db in try RecurringRuleRecord.delete(db, table: .private, ids: [rule.id]) }
                await rules.reload()
                Logger.shared.info("[RecurringRuleRepository] Moved rule \(rule.id) to shared")
            }
        }
    }

    /// Writes a private rule. One that was shared moves: its shared row goes in the same store
    /// transaction, then it is deleted from the document (other devices drop it). When that fails the
    /// rebuild that follows brings the shared row back, and reads show the rule as shared.
    func savePrivate(_ rule: RecurringRule) async throws {
        let wasShared = try await store.writer.read { db in try RecurringRuleRecord.exists(db, table: .shared, id: rule.id) }
        guard wasShared else {
            try await store.writer.write { db in try RecurringRuleRecord(rule).upsert(into: .private, db) }
            await rules.reload()
            return
        }
        try await writeGate.write {
            try await store.writer.write { db in
                try RecurringRuleRecord(rule).upsert(into: .private, db)
                try RecurringRuleRecord.delete(db, table: .shared, ids: [rule.id])
            }
            await rules.reload()
            try await automergeStorage.delete(id: rule.id, type: RecurringRule.self)
            Logger.shared.info("[RecurringRuleRepository] Moved rule \(rule.id) to private")
        }
    }

    /// Every rule, shared and private, oldest first. A rule in both tables (a move in
    /// progress or interrupted) is listed once, as shared.
    @Sendable
    static func fetchRules(_ db: Database) throws -> [RecurringRule] {
        let shared = try RecurringRuleRecord.fetchRules(db, table: .shared)
        let sharedIds = Set(shared.map(\.id))
        let privateRules = try RecurringRuleRecord.fetchRules(db, table: .private).filter { !sharedIds.contains($0.id) }
        return (shared + privateRules).sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
    }

    static func fetchRule(id: String, in db: Database) throws -> RecurringRule? {
        for table in [RecurringRuleRecord.Table.shared, .private] {
            if let record = try RecurringRuleRecord.fetchOne(db, table: table, id: id) {
                return record.toDomain(scope: table.scope)
            }
        }
        return nil
    }

    /// Adds `day` to the rule's skipped days in `table`. Returns the updated rule, or nil when there was
    /// nothing to write (the rule is gone, or already skips the day).
    static func addSkippedDay(
        _ day: CalendarDay,
        toRuleId id: String,
        in table: RecurringRuleRecord.Table,
        _ db: Database
    ) throws -> RecurringRule? {
        guard var rule = try RecurringRuleRecord.fetchOne(db, table: table, id: id)?.toDomain(scope: table.scope) else {
            Logger.shared.info("[RecurringRuleRepository] Not skipping \(day) of rule \(id): the rule is gone")
            return nil
        }
        guard rule.skippedDates.insert(day).inserted else { return nil }
        rule.updatedAt = Date()
        try RecurringRuleRecord(rule).upsert(into: table, db)
        return rule
    }
}
