import CoreDomain
import Foundation
import GRDB

/// What a transaction write changed, to be written to the document afterwards.
struct TransactionMutation: Sendable {
    // MARK: - Public Variables

    var saves: [Transaction] = []
    var deletes: [String] = []
}

/// Transaction writes in the store. A split is its parts (ADR 0067): deleting a part deletes only that
/// row, and the split's total is the sum of what is left. Each runs inside the caller's write
/// transaction, so a failure leaves the store unchanged.
/// Created and updated transactions get their tags normalized (`TagName`), so every entry point writes
/// the same names to the store and the document.
enum TransactionWrites {
    // MARK: - Public Methods

    static func create(_ transaction: Transaction, in db: Database) throws -> TransactionMutation {
        var created = transaction
        created.tags = TagName.normalized(transaction.tags)
        try TransactionRecord.write(created, in: db)
        return TransactionMutation(saves: [created])
    }

    static func update(
        _ transaction: Transaction,
        now: Date,
        in db: Database
    ) throws -> TransactionMutation {
        var updated = transaction
        updated.tags = TagName.normalized(transaction.tags)
        updated.updatedAt = now
        try TransactionRecord.write(updated, in: db)
        return TransactionMutation(saves: [updated])
    }

    static func delete(id: String, in db: Database) throws -> TransactionMutation {
        _ = try TransactionRecord.deleteOne(db, key: id)
        return TransactionMutation(deletes: [id])
    }

    /// Applies `operations` in order. A transaction saved several times is saved once, in its final
    /// state, and not at all once deleted.
    static func batch(
        _ operations: [TransactionBatchOperation],
        now: Date,
        in db: Database,
        onProgress: ((Int) -> Void)? = nil
    ) throws -> TransactionMutation {
        var mutation = TransactionMutation()
        for (index, operation) in operations.enumerated() {
            switch operation {
            case .create(let transaction):
                mutation.saves += try create(transaction, in: db).saves
            case .update(let transaction):
                mutation.saves += try update(transaction, now: now, in: db).saves
            case let .reassignCategory(id, expectedCategoryId, replacementCategoryId):
                if var existing = try fetch(id, in: db), existing.categoryId == expectedCategoryId {
                    existing.categoryId = replacementCategoryId
                    existing.updatedAt = now
                    try TransactionRecord.write(existing, in: db)
                    mutation.saves.append(existing)
                }
            case .delete(let id):
                mutation.deletes += try delete(id: id, in: db).deletes
            }
            onProgress?(index)
        }
        let deleted = Set(mutation.deletes)
        var saved = Set<String>()
        let finalSaves = mutation.saves.reversed().filter { saved.insert($0.id).inserted && !deleted.contains($0.id) }
        mutation.saves = finalSaves.reversed()
        return mutation
    }

    static func fetch(_ id: String, in db: Database) throws -> Transaction? {
        try TransactionRecord.fetchOne(db, key: id)?.toDomain()
    }
}
