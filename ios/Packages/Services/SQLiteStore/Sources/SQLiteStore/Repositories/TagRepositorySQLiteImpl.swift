import Analytics
import Combine
import CoreDomain
import CoreUtilities
import Foundation
import GRDB
import StorageApi

/// Tags: the ones top-level transactions use (`transaction_tag`) plus the ones created on this device
/// that nothing uses yet (the local `tag` table). The list is derived; tags have no entity of their own
/// in the document (ADR 0040).
///
/// Renaming or removing a tag changes, in one store write, every transaction and recurring rule that
/// has it and the local-only places that keep tag names (favorites, drafts, the unused-tag table), so a
/// favorite, draft or rule's next occurrence can't bring a removed tag back. The changed transactions
/// and shared rules then go to the document, one batch each, through `SyncWriteGate`.
public final class TagRepositorySQLiteImpl: TagRepository {
    // MARK: - Public Variables

    /// Every tag with its count, by name; republished when transactions or local tags change.
    public var tagUsagePublisher: AnyPublisher<[TagUsage], Never> {
        usage.publisher
    }

    // MARK: - Constructors

    public init(
        store: LocalStore,
        automergeStorage: SyncableStorageProtocol,
        writeGate: SyncWriteGate = SyncWriteGate(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.store = store
        self.automergeStorage = automergeStorage
        self.writeGate = writeGate
        self.now = now
        usage = ObservedQuery(
            store: store,
            initial: [],
            tables: [TransactionRecord.tagTableName, TransactionRecord.databaseTableName, TagRecord.databaseTableName],
            fetch: Self.fetchUsage
        )
    }

    // MARK: - Public Methods

    public func tagUsage() async throws -> [TagUsage] {
        try await store.writer.read(Self.fetchUsage)
    }

    /// Every tag name, used or not, sorted.
    public func getAllTags() async throws -> [String] {
        try await tagUsage().map(\.name)
    }

    /// Keeps `name` (normalized, `TagName`) as a tag of this device until a transaction uses it.
    public func addTag(_ name: String) async throws {
        guard let normalized = TagName.normalized(name) else {
            Logger.shared.info("[TagRepository] Not adding a tag with an empty name")
            return
        }
        let createdAt = StoredValue.milliseconds(now())
        try await store.writer.write { db in
            try TagRecord(name: normalized, createdAt: createdAt).insert(db, onConflict: .ignore)
        }
        await usage.reload()
    }

    /// Replaces this device's unused-tag list (used tags stay: they come from transactions).
    public func saveAll(_ tags: [String]) async throws {
        let names = Set(TagName.normalized(tags))
        let createdAt = StoredValue.milliseconds(now())
        try await store.writer.write { db in
            _ = try TagRecord.deleteAll(db)
            for name in names.sorted() {
                try TagRecord(name: name, createdAt: createdAt).insert(db)
            }
        }
        await usage.reload()
    }

    /// Forgets an unused tag of this device; transactions keep their tags (see `removeTag`).
    public func deleteTag(_ name: String) async throws {
        _ = try await store.writer.write { db in try TagRecord.deleteOne(db, key: name) }
        await usage.reload()
    }

    /// Renames the tag on every transaction, favorite, draft and recurring rule that has it. `newName` is normalized
    /// (`TagName`); `name` is matched as stored, so a tag another app wrote unnormalized can be renamed.
    /// Tags are a set, so renaming onto a tag already there merges the two.
    /// - Throws: `TagNameError.empty` when nothing is left of `newName`.
    public func renameTag(_ name: String, to newName: String) async throws {
        guard let newName = TagName.normalized(newName) else { throw TagNameError.empty }
        guard newName != name else { return }
        let createdAt = StoredValue.milliseconds(now())
        try await rewrite(tag: name) { tags in
            var seen = Set<String>()
            return tags.map { $0 == name ? newName : $0 }.filter { seen.insert($0).inserted }
        } unusedTag: { db in
            guard try TagRecord.deleteOne(db, key: name) else { return }
            try TagRecord(name: newName, createdAt: createdAt).insert(db, onConflict: .ignore)
        }
    }

    /// Removes the tag from every transaction, favorite, draft and recurring rule that has it, and from
    /// this device's unused tags.
    public func removeTag(_ name: String) async throws {
        try await rewrite(tag: name) { tags in
            tags.filter { $0 != name }
        } unusedTag: { db in
            _ = try TagRecord.deleteOne(db, key: name)
        }
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let writeGate: SyncWriteGate
    private let now: @Sendable () -> Date
    private let usage: ObservedQuery<[TagUsage]>
}

// MARK: - Private Methods

private extension TagRepositorySQLiteImpl {
    /// Tags of non-draft transactions with their counts, then unused local tags with 0. The parts of a
    /// split all carry its tags and count as one use (distinct `groupId`).
    @Sendable
    static func fetchUsage(_ db: Database) throws -> [TagUsage] {
        let rows = try Row.fetchAll(db, sql: """
            WITH used AS (
                SELECT tt.tag AS name, COUNT(DISTINCT COALESCE(t.groupId, t.id)) AS uses
                FROM transaction_tag tt
                JOIN "transaction" t ON t.id = tt.transactionId
                WHERE t.isDraft = 0
                GROUP BY tt.tag
            )
            SELECT name, uses FROM used
            UNION ALL
            SELECT name, 0 FROM tag WHERE name NOT IN (SELECT name FROM used)
            ORDER BY 1
            """)
        return rows.map { TagUsage(name: $0[0], count: $0[1]) }
    }

    /// Applies `change` to the tags of every transaction, favorite, draft and recurring rule that has `tag`.
    ///
    /// Split parts and private and shared rules are included. `unusedTag` is applied to the local tag table
    /// in the same store write. The changed transactions and shared rules are then saved to the document,
    /// one batch each. Favorites, drafts and private rules are local-only, and their publishers follow the
    /// write through table observation.
    func rewrite(
        tag: String,
        change: @escaping @Sendable ([String]) -> [String],
        unusedTag: @escaping @Sendable (Database) throws -> Void
    ) async throws {
        let now = now()
        try await writeGate.write {
            let (changed, changedRules) = try await store.writer.write { db -> ([Transaction], [RecurringRule]) in
                let ids = try String.fetchAll(db, sql: "SELECT transactionId FROM transaction_tag WHERE tag = ?", arguments: [tag])
                var changed: [Transaction] = []
                for id in ids {
                    guard var transaction = try TransactionWrites.fetch(id, in: db) else { continue }
                    transaction.tags = change(transaction.tags)
                    transaction.updatedAt = now
                    try TransactionRecord.write(transaction, in: db)
                    changed.append(transaction)
                }
                try Self.rewriteFavorites(tag: tag, change: change, in: db)
                try Self.rewriteDrafts(tag: tag, change: change, in: db)
                let changedRules = try Self.rewriteRecurringRules(tag: tag, change: change, now: now, in: db)
                try unusedTag(db)
                return (changed, changedRules)
            }
            await usage.reload()
            if !changed.isEmpty {
                for try await _ in automergeStorage.saveBatch(changed.map { ($0, $0.id) }) {}
                Logger.shared.info("Changed tag \(tag) on \(changed.count) transactions")
            }
            if !changedRules.isEmpty {
                for try await _ in automergeStorage.saveBatch(changedRules.map { ($0, $0.id) }) {}
                Logger.shared.info("Changed tag \(tag) on \(changedRules.count) shared recurring rules")
            }
        }
    }

    static func rewriteFavorites(
        tag: String,
        change: ([String]) -> [String],
        in db: Database
    ) throws {
        for var record in try FavoriteRecord.fetchAll(db) where record.tags.contains(tag) {
            record.tags = change(record.tags)
            try record.update(db, columns: [FavoriteRecord.Columns.tags])
        }
    }

    /// Rewrites the tags of the recurring rules in both tables, so their next occurrences
    /// carry the new name. Returns the changed shared rules, which the caller writes to the document.
    static func rewriteRecurringRules(
        tag: String,
        change: ([String]) -> [String],
        now: Date,
        in db: Database
    ) throws -> [RecurringRule] {
        var changedShared: [RecurringRule] = []
        for table in RecurringRuleRecord.Table.allCases {
            for var record in try RecurringRuleRecord.fetchAll(db, table: table) where record.tags.contains(tag) {
                record.tags = change(record.tags)
                record.updatedAt = StoredValue.milliseconds(now)
                try record.upsert(into: table, db)
                if table == .shared {
                    changedShared.append(record.toDomain(scope: .shared))
                }
            }
        }
        return changedShared
    }

    /// Rewrites the tags of the drafts, skipping one that can't be read.
    ///
    /// The skipped draft is logged with its id, not the dictation. ``getDrafts()`` removes such rows, and one
    /// of them mustn't block the rename or removal.
    static func rewriteDrafts(
        tag: String,
        change: ([String]) -> [String],
        in db: Database
    ) throws {
        for row in try DraftRecord.fetchAll(db) {
            let draft: TransactionDraft
            do {
                draft = try row.toDomain()
            } catch {
                Logger.shared.error("[TagRepository] Skipping unreadable draft \(row.id): \(error)")
                continue
            }
            guard draft.transaction.tags.contains(tag) else { continue }
            var transaction = draft.transaction
            transaction.tags = change(transaction.tags)
            var updated = draft
            updated.replaceTransaction(transaction)
            try DraftRecord.from(updated).update(db, columns: [DraftRecord.Columns.transactionData])
        }
    }
}
