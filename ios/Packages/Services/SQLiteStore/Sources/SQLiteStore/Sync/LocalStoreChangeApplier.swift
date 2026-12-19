import CoreDomain
import Foundation
import GRDB
import StorageApi

/// Brings the store up to date with an external change by re-reading only the entities it touched.
///
/// Nothing is rebuilt from the whole document. The result matches a full rebuild: the `ReferenceRepair`
/// rules apply, and balances are computed on read.
///
/// When an account or category was created or deleted, the caller is asked for a full rebuild instead,
/// because that can hide, show or repoint any number of transactions. The parts of a split are independent
/// rows (ADR 0067), so a changed part never affects another one.
///
/// Recurring rules are always applied here, created and deleted ones included: nothing refers to a
/// rule that `ReferenceRepair` would have to fix, and a rebuild costs a full document read.
///
/// Budget lines are always applied here, created and deleted ones included: nothing in the store
/// refers to a line, and a line whose category is missing is kept (the Budgets feature hides it).
///
/// Merchant categories likewise: nothing refers to a mapping, and one whose category is missing is
/// kept (it reads as no mapping, and comes back with the category).
///
/// The document is read first; the store changes in one write transaction.
struct LocalStoreChangeApplier {
    // MARK: - Public Variables

    enum Outcome: Equatable {
        /// Applied. Carries the transactions written to the store.
        case applied(upsertedTransactions: [Transaction])
        case needsFullRebuild
    }

    // MARK: - Constructors

    init(
        store: LocalStore,
        storage: SyncableStorageProtocol
    ) {
        self.store = store
        self.storage = storage
    }

    // MARK: - Public Methods

    /// - Parameter changes: changed entity ids keyed by collection.
    func apply(_ changes: [DocumentCollection: Set<String>]) async throws -> Outcome {
        let transactionIds = changes[.transaction] ?? []
        let known = try await store.writer.read { db in
            KnownIds(
                accounts: Set(try String.fetchAll(db, sql: "SELECT id FROM account")),
                categories: Set(try String.fetchAll(db, sql: "SELECT id FROM category"))
            )
        }

        let accounts: [String: Account] = try await fetch(changes[.account])
        let categories: [String: SpendingCategory] = try await fetch(changes[.spendingCategory])
        guard keepsIdSet(known.accounts, changed: changes[.account], present: accounts),
              keepsIdSet(known.categories, changed: changes[.spendingCategory], present: categories) else {
            return .needsFullRebuild
        }
        let fetchedTransactions: [String: Transaction] = try await fetch(transactionIds)
        let ruleIds = changes[.recurringRule] ?? []
        let rules: [String: RecurringRule] = try await fetch(ruleIds)
        rules.values.forEach(RecurringRuleRecord.logDroppedSkippedDays(of:))
        let budgetLineIds = changes[.budgetLine] ?? []
        let budgetLines: [String: BudgetLine] = try await fetch(budgetLineIds)
        let merchantCategoryIds = changes[.merchantCategory] ?? []
        let merchantCategories: [String: MerchantCategory] = try await fetch(merchantCategoryIds)
        let present = fetchedTransactions.values
            .filter { ReferenceRepair.hasAccounts($0, accountIds: known.accounts) }
            .map { ReferenceRepair.clearingMissingReferences($0, categoryIds: known.categories) }

        return try await store.writer.write { db -> Outcome in
            for account in accounts.values {
                try AccountRecord.from(account).upsert(db)
            }
            for category in categories.values {
                try CategoryRecord.from(ReferenceRepair.repairedCategory(category, categoryIds: known.categories)).upsert(db)
            }
            try Self.applyRecurringRules(rules, changedIds: ruleIds, in: db)
            try Self.applyBudgetLines(budgetLines, changedIds: budgetLineIds, in: db)
            try Self.applyMerchantCategories(merchantCategories, changedIds: merchantCategoryIds, in: db)
            let upserted = try Self.applyTransactions(present, changedIds: transactionIds, in: db)
            return .applied(upsertedTransactions: upserted)
        }
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let storage: SyncableStorageProtocol
}

// MARK: - Private Methods

private extension LocalStoreChangeApplier {
    struct KnownIds: Sendable {
        let accounts: Set<String>
        let categories: Set<String>
    }

    /// Reads the changed ids from the document. Ids missing from the result were deleted.
    func fetch<T: Codable & Identifiable>(_ ids: Set<String>?) async throws -> [String: T] where T.ID == String {
        var entities: [String: T] = [:]
        for id in ids ?? [] {
            if let entity: T = try await storage.fetch(id: id) {
                entities[id] = entity
            }
        }
        return entities
    }

    /// True when every changed id exists in the document exactly when it exists in the store.
    func keepsIdSet<T>(_ existing: Set<String>, changed: Set<String>?, present: [String: T]) -> Bool {
        Set(present.keys) == (changed ?? []).intersection(existing)
    }

    /// Replaces the changed transactions with what the document holds now; ids it no longer has (or
    /// that `ReferenceRepair` drops) were deleted.
    static func applyTransactions(
        _ present: [Transaction],
        changedIds: Set<String>,
        in db: Database
    ) throws -> [Transaction] {
        guard !changedIds.isEmpty else { return [] }
        _ = try TransactionRecord.deleteAll(db, keys: Array(changedIds.subtracting(present.map(\.id))))
        for transaction in present {
            try TransactionRecord.write(transaction, in: db)
        }
        return present
    }

    /// Replaces the changed shared rules with what the document holds now; ids it no longer has were
    /// deleted (or made private on another device). Private rules aren't touched.
    static func applyRecurringRules(
        _ present: [String: RecurringRule],
        changedIds: Set<String>,
        in db: Database
    ) throws {
        for rule in present.values {
            try RecurringRuleRecord(rule).upsert(into: .shared, db)
        }
        try RecurringRuleRecord.delete(db, table: .shared, ids: Array(changedIds.subtracting(present.keys)))
    }

    /// Replaces the changed lines with what the document holds now; ids it no longer has were deleted.
    static func applyBudgetLines(
        _ present: [String: BudgetLine],
        changedIds: Set<String>,
        in db: Database
    ) throws {
        for line in present.values {
            try BudgetLineRecord.from(line).upsert(db)
        }
        _ = try BudgetLineRecord.deleteAll(db, keys: Array(changedIds.subtracting(present.keys)))
    }

    /// Replaces the changed mappings with what the document holds now; ids it no longer has were deleted.
    static func applyMerchantCategories(
        _ present: [String: MerchantCategory],
        changedIds: Set<String>,
        in db: Database
    ) throws {
        for mapping in present.values {
            try MerchantCategoryRecord.from(mapping).upsert(db)
        }
        _ = try MerchantCategoryRecord.deleteAll(db, keys: Array(changedIds.subtracting(present.keys)))
    }
}
