import CoreDomain
import GRDB
@testable import SQLiteStore
import XCTest

/// One test group per migration (ADR 0039): what it creates, and that existing rows survive.
final class LocalStoreMigratorTests: XCTestCase {
    // MARK: - Registration

    func testEveryMigrationIsRegisteredInOrder() {
        XCTAssertEqual(LocalStoreMigrator.migrator.migrations, LocalStoreMigrator.Migration.allCases.map(\.rawValue))
    }

    // MARK: - v1

    func testV1CreatesTablesAndIndexes() throws {
        let store = try LocalStore.inMemory()
        try store.writer.read { db in
            let tables = Set(try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'grdb_%' AND name NOT LIKE 'transaction_fts_%'"))
            XCTAssertEqual(tables, [
                "account", "category", "transaction", "transaction_tag", "transaction_fts",
                "favorite", "tag", "draft", "recurring_rule", "recurring_rule_local", "recurring_reminder",
                "budget_line", "merchant_category"
            ], "every table after all migrations (v4 adds merchant_category)")
            let indexes = Set(try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_%'"))
            XCTAssertEqual(indexes, [
                "transaction_date", "transaction_from_account", "transaction_to_account",
                "transaction_category", "transaction_group", "transaction_tag_tag",
                "draft_recurring_rule"
            ])
            let triggers = Set(try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'trigger'"))
            XCTAssertEqual(triggers, ["transaction_fts_insert", "transaction_fts_delete", "transaction_fts_update"])
        }
    }

    func testV1KeepsSearchIndexInStepWithInsertUpdateAndDelete() throws {
        let store = try LocalStore.inMemory()
        var transaction = makeTransaction(description: "Café Grand")
        try store.writer.write { db in try TransactionRecord.write(transaction, in: db) }
        XCTAssertEqual(try searchHits("cafe", in: store), [transaction.id])

        transaction.description = "Bakery"
        try store.writer.write { db in try TransactionRecord.write(transaction, in: db) }
        XCTAssertEqual(try searchHits("cafe", in: store), [])
        XCTAssertEqual(try searchHits("baker", in: store), [transaction.id])

        _ = try store.writer.write { db in try TransactionRecord.deleteOne(db, key: transaction.id) }
        XCTAssertEqual(try searchHits("baker", in: store), [])
    }

    func testV1ReplacesTagRowsOnWriteAndDropsThemWithTheTransaction() throws {
        let store = try LocalStore.inMemory()
        var transaction = makeTransaction(tags: ["trip", "food"])
        try store.writer.write { db in try TransactionRecord.write(transaction, in: db) }
        XCTAssertEqual(try tagRows(in: store), ["food", "trip"])

        transaction.tags = ["trip", "kids"]
        try store.writer.write { db in try TransactionRecord.write(transaction, in: db) }
        XCTAssertEqual(try tagRows(in: store), ["kids", "trip"])

        _ = try store.writer.write { db in try TransactionRecord.deleteOne(db, key: transaction.id) }
        XCTAssertEqual(try tagRows(in: store), [])
    }

    func testV1RecurringRuleTablesHaveTheSameColumns() throws {
        let store = try LocalStore.inMemory()
        try store.writer.read { db in
            let shared = try db.columns(in: "recurring_rule").map(\.name)
            let local = try db.columns(in: "recurring_rule_local").map(\.name)
            XCTAssertEqual(shared, local)
            XCTAssertEqual(shared, RecurringRuleRecord.Columns.allCases.map(\.rawValue))
            XCTAssertEqual(try db.primaryKey("recurring_rule").columns, ["id"])
            XCTAssertEqual(try db.columns(in: "recurring_reminder").map(\.name), ["ruleId", "isEnabled", "timeMinutes"])
            XCTAssertEqual(try db.primaryKey("recurring_reminder").columns, ["ruleId"])
        }
    }

    func testV1RecurringRuleRoundTripsThroughBothTables() throws {
        let store = try LocalStore.inMemory()
        let draftRule = RecurringRule(
            id: "r1",
            scope: .private,
            type: .income,
            amount: nil,
            accountId: nil,
            categoryId: "c1",
            description: "Salary",
            tags: ["work"],
            frequency: RecurrenceFrequency(storedValue: "fortnightly"),
            interval: 2,
            startDate: try XCTUnwrap(CalendarDay(string: "2026-01-31")),
            generateFrom: try XCTUnwrap(CalendarDay(string: "2026-02-01")),
            skippedDates: [try XCTUnwrap(CalendarDay(string: "2026-03-14"))],
            createdAt: Constants.date,
            updatedAt: Constants.date
        )
        var automaticRule = draftRule
        automaticRule.scope = .shared
        automaticRule.addAutomatically = true
        automaticRule.amount = Amount(rawValue: 9_000_000)
        automaticRule.accountId = "a1"
        try store.writer.write { db in
            try RecurringRuleRecord(automaticRule).upsert(into: .shared, db)
            try RecurringRuleRecord(draftRule).upsert(into: .private, db)
        }
        try store.writer.read { db in
            XCTAssertEqual(try RecurringRuleRecord.fetchRules(db, table: .shared), [automaticRule])
            XCTAssertEqual(try RecurringRuleRecord.fetchRules(db, table: .private), [draftRule])
            let row = try XCTUnwrap(try Row.fetchOne(db, sql: "SELECT amount, tags, skippedDates, startDate, accountId FROM recurring_rule_local"))
            XCTAssertTrue(row.hasNull(atIndex: 0), "Any amount is NULL")
            XCTAssertTrue(row.hasNull(atIndex: 4), "Any account is NULL")
            let tags: String = row["tags"]
            let skippedDates: String = row["skippedDates"]
            let startDate: String = row["startDate"]
            XCTAssertEqual(tags, "[\"work\"]")
            XCTAssertEqual(skippedDates, "[\"2026-03-14\"]")
            XCTAssertEqual(startDate, "2026-01-31")
        }
    }

    /// Only private (draft) rules may have Any account; every rule has a category.
    func testV1RecurringRuleNullability() throws {
        let store = try LocalStore.inMemory()
        try store.writer.read { db in
            let shared = Dictionary(uniqueKeysWithValues: try db.columns(in: "recurring_rule").map { ($0.name, $0.isNotNull) })
            let local = Dictionary(uniqueKeysWithValues: try db.columns(in: "recurring_rule_local").map { ($0.name, $0.isNotNull) })
            XCTAssertEqual(shared["accountId"], true)
            XCTAssertEqual(local["accountId"], false)
            XCTAssertEqual(shared["categoryId"], true)
            XCTAssertEqual(local["categoryId"], true)
        }
    }

    func testV1DraftRecurrenceColumnsAreNullForSiriDrafts() throws {
        let store = try LocalStore.inMemory()
        let draft = TransactionDraft(transaction: makeTransaction(), spokenText: "coffee", createdAt: Constants.date)
        try store.writer.write { db in try DraftRecord.from(draft).insert(db) }
        try store.writer.read { db in
            let row = try XCTUnwrap(try Row.fetchOne(db, sql: "SELECT recurringRuleId, occurrenceDay FROM draft"))
            XCTAssertTrue(row.hasNull(atIndex: 0))
            XCTAssertTrue(row.hasNull(atIndex: 1))
        }
    }

    func testV1FileReopensWithItsRowsAndNoPendingMigration() throws {
        let url = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString)
            .appending(path: LocalStore.fileName)
        defer { LocalStore.removeFiles(at: url) }
        let favorite = Favorite(accountId: "a1", categoryId: "c1", createdAt: Constants.date, updatedAt: Constants.date)

        let first = try LocalStore.open(at: url)
        try first.writer.write { db in try FavoriteRecord.from(favorite).insert(db) }

        let reopened = try LocalStore.open(at: url)
        try reopened.writer.read { db in
            XCTAssertEqual(try FavoriteRecord.fetchAll(db).map { $0.toDomain() }, [favorite])
            XCTAssertEqual(
                try LocalStoreMigrator.migrator.appliedMigrations(db),
                LocalStoreMigrator.Migration.allCases.map(\.rawValue)
            )
        }
    }

    func testV1BudgetLineTable_HasItsColumnsAndRoundTripsALine() throws {
        let store = try LocalStore.inMemory()
        let lines = [
            BudgetLine.category("c1", amount: Amount(rawValue: 5_000_000), currencyCode: "EUR"),
            BudgetLine.income(amount: Amount(rawValue: 42_000_000), currencyCode: "USD")
        ]
        try store.writer.write { db in
            for line in lines {
                try BudgetLineRecord.from(line).insert(db)
            }
        }
        try store.writer.read { db in
            XCTAssertEqual(try db.columns(in: "budget_line").map(\.name), ["id", "kind", "categoryId", "amount", "currencyCode"])
            XCTAssertEqual(try db.primaryKey("budget_line").columns, ["id"])
            XCTAssertEqual(try BudgetLineRecord.fetchLines(db), lines.sorted { $0.id < $1.id })
            let row = try XCTUnwrap(try Row.fetchOne(db, sql: "SELECT categoryId, amount FROM budget_line WHERE id = 'income'"))
            XCTAssertTrue(row.hasNull(atIndex: 0), "income has no category")
            let amount: Int64 = row["amount"]
            XCTAssertEqual(amount, 42_000_000)
        }
    }

    // MARK: - v2

    func testV2DropsTransactionProjectIdAndKeepsRowsAndSearch() throws {
        let queue = try DatabaseQueue()
        try LocalStoreMigrator.migrator.migrate(queue, upTo: LocalStoreMigrator.Migration.v1.rawValue)
        let transaction = makeTransaction(description: "Café Grand", tags: ["trip"])
        try queue.write { db in
            try insertTransactionBeforeV5(transaction, in: db)
            try db.execute(sql: #"UPDATE "transaction" SET projectId = 'p1' WHERE id = ?"#, arguments: [transaction.id])
        }

        // Up to v2 only: v4 empties the synced tables.
        try LocalStoreMigrator.migrator.migrate(queue, upTo: LocalStoreMigrator.Migration.v2.rawValue)

        let store = LocalStore(writer: queue)
        try queue.read { db in
            XCTAssertFalse(try db.columns(in: "transaction").map(\.name).contains("projectId"))
            XCTAssertEqual(try String.fetchAll(db, sql: #"SELECT id FROM "transaction""#), [transaction.id])
        }
        XCTAssertEqual(try searchHits("cafe", in: store), [transaction.id], "rowids survive, so search still finds the row")
        XCTAssertEqual(try tagRows(in: store), ["trip"])
    }

    // MARK: - v3

    func testV3AddsWalletColumnsToDraft() throws {
        let store = try LocalStore.inMemory()
        try store.writer.read { db in
            let columns = try db.columns(in: "draft").map(\.name)
            XCTAssertEqual(Array(columns.suffix(2)), ["walletMerchant", "walletCard"])
        }
    }

    func testV3KeepsDraftsMadeBeforeItWithNullWalletColumns() throws {
        let queue = try DatabaseQueue()
        try LocalStoreMigrator.migrator.migrate(queue, upTo: LocalStoreMigrator.Migration.v2.rawValue)
        try insertDraft(id: "d1", spokenText: "coffee", in: queue)

        try LocalStoreMigrator.migrator.migrate(queue)

        try queue.read { db in
            let records = try DraftRecord.fetchAll(db)
            XCTAssertEqual(records.map(\.id), ["d1"])
            XCTAssertEqual(records.first?.spokenText, "coffee")
            XCTAssertNil(records.first?.walletMerchant)
            XCTAssertNil(records.first?.walletCard)
        }
    }

    /// TestFlight 0.9 (17) and (18) recorded `v2` for the wallet columns, so GRDB skips
    /// main's `v2` there: `v3` keeps their wallet drafts and drops the leftover `projectId`.
    func testV3OnTask103BetaStore_keepsWalletDraftsAndDropsProjectId() throws {
        let queue = try DatabaseQueue()
        try LocalStoreMigrator.migrator.migrate(queue, upTo: LocalStoreMigrator.Migration.v1.rawValue)
        try queue.write { db in
            try db.alter(table: "draft") { table in
                table.add(column: "walletMerchant", .text)
                table.add(column: "walletCard", .text)
            }
            try db.execute(sql: "INSERT INTO grdb_migrations (identifier) VALUES ('v2')")
        }
        try insertDraft(id: "d1", spokenText: "", walletMerchant: "Lidl", walletCard: "Visa", in: queue)

        try LocalStoreMigrator.migrator.migrate(queue)

        try queue.read { db in
            XCTAssertFalse(try db.columns(in: "transaction").map(\.name).contains("projectId"))
            let records = try DraftRecord.fetchAll(db)
            XCTAssertEqual(records.first?.walletMerchant, "Lidl")
            XCTAssertEqual(records.first?.walletCard, "Visa")
            XCTAssertEqual(
                try LocalStoreMigrator.migrator.appliedMigrations(db),
                LocalStoreMigrator.Migration.allCases.map(\.rawValue)
            )
        }
    }

    func testV3WalletDraftRoundTrips() throws {
        let store = try LocalStore.inMemory()
        let draft = TransactionDraft(
            transaction: makeTransaction(description: "Lidl"),
            spokenText: "",
            walletMerchant: "Lidl",
            walletCard: "DebitMastercard",
            createdAt: Constants.date
        )
        try store.writer.write { db in try DraftRecord.from(draft).insert(db) }
        try store.writer.read { db in
            let stored = try XCTUnwrap(try DraftRecord.fetchOne(db)).toDomain()
            XCTAssertEqual(stored.walletMerchant, "Lidl")
            XCTAssertEqual(stored.walletCard, "DebitMastercard")
        }
    }

    // MARK: - v4

    func testV4MerchantCategoryTable_HasItsColumnsAndRoundTripsAMapping() throws {
        let store = try LocalStore.inMemory()
        let mapping = MerchantCategory(id: "lidl", merchant: "Lidl", categoryId: "groceries")

        try store.writer.write { db in try MerchantCategoryRecord.from(mapping).insert(db) }

        try store.writer.read { db in
            XCTAssertEqual(try db.columns(in: "merchant_category").map(\.name), ["id", "merchant", "categoryId"])
            XCTAssertEqual(try db.primaryKey("merchant_category").columns, ["id"])
            XCTAssertEqual(try MerchantCategoryRecord.fetchMappings(db), [mapping])
        }
    }

    /// Mappings that reached the document while this device ran an older build are only in the
    /// document: v4 empties the synced tables, so the next open fills the store from all of it.
    func testV4EmptiesSyncedTablesAndKeepsLocalOnlyRows() throws {
        let queue = try DatabaseQueue()
        try LocalStoreMigrator.migrator.migrate(queue, upTo: LocalStoreMigrator.Migration.v3.rawValue)
        try queue.write { db in
            try AccountRecord.from(Account(id: "a1", name: "Cash", type: .cash, currencyCode: "EUR")).insert(db)
            try CategoryRecord.from(SpendingCategory(id: "c1", name: "Food")).insert(db)
            try insertTransactionBeforeV5(makeTransaction(description: "Café Grand", tags: ["trip"]), in: db)
            try BudgetLineRecord.from(.income(amount: 4_000, currencyCode: "EUR")).insert(db)
            try RecurringRuleRecord(try Self.rule(id: "shared-rule", scope: .shared)).upsert(into: .shared, db)
            try RecurringRuleRecord(try Self.rule(id: "private-rule", scope: .private)).upsert(into: .private, db)
            try RecurringReminderRecord.from(RecurringReminder(ruleId: "private-rule", isEnabled: true)).insert(db)
            try FavoriteRecord.from(
                Favorite(accountId: "a1", categoryId: "c1", createdAt: Constants.date, updatedAt: Constants.date)
            ).insert(db)
            try TagRecord(name: "kids", createdAt: 1_000).insert(db)
        }
        try insertDraft(id: "d1", spokenText: "", walletMerchant: "Lidl", walletCard: "Visa", in: queue)

        try LocalStoreMigrator.migrator.migrate(queue, upTo: LocalStoreMigrator.Migration.v4.rawValue)

        try queue.read { db in
            for table in ["transaction", "transaction_tag", "account", "category", "recurring_rule", "budget_line"] {
                XCTAssertEqual(try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \"\(table)\""), 0, table)
            }
            for table in ["recurring_rule_local", "recurring_reminder", "favorite", "tag"] {
                XCTAssertEqual(try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \"\(table)\""), 1, "\(table) is local-only")
            }
            XCTAssertEqual(
                try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM transaction_fts WHERE transaction_fts MATCH '\"cafe\"'"),
                0,
                "the search index follows the transactions"
            )
            XCTAssertEqual(try DraftRecord.fetchAll(db).map(\.walletMerchant), ["Lidl"], "local-only rows stay")
        }
    }

    // MARK: - v5

    /// Splits without a parent record (ADR 0067): the parent rows and `childrenIds` of older builds go,
    /// and the next open fills the store from the document under the new model.
    func testV5RenamesParentIdToGroupIdAndEmptiesSyncedTablesKeepingLocalOnlyRows() throws {
        let queue = try DatabaseQueue()
        try LocalStoreMigrator.migrator.migrate(queue, upTo: LocalStoreMigrator.Migration.v4.rawValue)
        try queue.write { db in
            try AccountRecord.from(Account(id: "a1", name: "Cash", type: .cash, currencyCode: "EUR")).insert(db)
            try MerchantCategoryRecord.from(MerchantCategory(id: "lidl", merchant: "Lidl", categoryId: "c1")).insert(db)
            try insertTransactionBeforeV5(makeTransaction(id: "parent", description: "Café Grand"), childrenIds: ["child"], in: db)
            try insertTransactionBeforeV5(makeTransaction(id: "child", tags: ["trip"]), parentId: "parent", in: db)
            try TagRecord(name: "kids", createdAt: 1_000).insert(db)
        }
        try insertDraft(id: "d1", spokenText: "", in: queue)

        try LocalStoreMigrator.migrator.migrate(queue)

        try queue.read { db in
            let columns = try db.columns(in: "transaction").map(\.name)
            XCTAssertTrue(columns.contains("groupId"))
            XCTAssertFalse(columns.contains("parentId"))
            XCTAssertFalse(columns.contains("childrenIds"))
            for table in ["transaction", "transaction_tag", "account", "merchant_category"] {
                XCTAssertEqual(try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \"\(table)\""), 0, table)
            }
            XCTAssertEqual(
                try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM transaction_fts WHERE transaction_fts MATCH '\"cafe\"'"),
                0,
                "the search index follows the transactions"
            )
            XCTAssertEqual(try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM tag"), 1, "local-only rows stay")
            XCTAssertEqual(try DraftRecord.fetchAll(db).map(\.id), ["d1"], "local-only rows stay")
        }
    }

    func testV5SplitPartRoundTripsWithItsGroupId() throws {
        let store = try LocalStore.inMemory()
        var part = makeTransaction(id: "part", description: "Lunch", tags: ["work"])
        part.groupId = "group"

        try store.writer.write { db in try TransactionRecord.write(part, in: db) }

        let read = try store.writer.read { db in
            try TransactionRecord.filter(TransactionRecord.Columns.groupId == "group").fetchAll(db).map { $0.toDomain() }
        }
        XCTAssertEqual(read, [part])
    }

    // MARK: - Constants

    private enum Constants {
        static let date = Date(timeIntervalSince1970: 1_790_000_000)
    }
}

// MARK: - Private Methods

private extension LocalStoreMigratorTests {
    static func rule(
        id: String,
        scope: RecurringRule.Scope
    ) throws -> RecurringRule {
        RecurringRule(
            id: id,
            scope: scope,
            type: .expense,
            amount: Amount(rawValue: 1_000_000),
            accountId: "a1",
            categoryId: "c1",
            description: "Rent",
            tags: [],
            frequency: RecurrenceFrequency(storedValue: "monthly"),
            interval: 1,
            startDate: try XCTUnwrap(CalendarDay(string: "2026-01-31")),
            generateFrom: try XCTUnwrap(CalendarDay(string: "2026-02-01")),
            skippedDates: [],
            createdAt: Constants.date,
            updatedAt: Constants.date
        )
    }

    func makeTransaction(
        id: String = UUID().uuidString,
        description: String? = nil,
        tags: [String] = []
    ) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: 12,
            fromAccountId: "a1",
            description: description,
            date: Constants.date,
            tags: tags,
            createdAt: Constants.date,
            updatedAt: Constants.date
        )
    }

    /// Writes a transaction with SQL in the schema before v5 (`parentId`, `childrenIds`), which
    /// `TransactionRecord` no longer matches.
    func insertTransactionBeforeV5(
        _ transaction: Transaction,
        parentId: String? = nil,
        childrenIds: [String] = [],
        in db: Database
    ) throws {
        let record = TransactionRecord.from(transaction)
        try db.execute(
            sql: """
                INSERT INTO "transaction" (
                    id, type, fromAmount, toAmount, fromAccountId, toAccountId, categoryId, description, notes,
                    date, tags, isDraft, createdBy, parentId, childrenIds, createdAt, updatedAt, searchText
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
            arguments: [
                record.id, record.type, record.fromAmount, record.toAmount, record.fromAccountId,
                record.toAccountId, record.categoryId, record.description, record.notes, record.date,
                StoredValue.json(record.tags), record.isDraft, record.createdBy, parentId,
                StoredValue.json(childrenIds), record.createdAt, record.updatedAt, record.searchText
            ]
        )
        for tag in transaction.tags {
            try db.execute(sql: "INSERT INTO transaction_tag (transactionId, tag) VALUES (?, ?)", arguments: [transaction.id, tag])
        }
    }

    func searchHits(_ query: String, in store: LocalStore) throws -> [String] {
        try store.writer.read { db in
            try String.fetchAll(db, sql: """
                SELECT t.id FROM "transaction" t
                WHERE t.rowid IN (SELECT rowid FROM transaction_fts WHERE transaction_fts MATCH ?)
                """, arguments: ["\"\(query)\""])
        }
    }

    func tagRows(in store: LocalStore) throws -> [String] {
        try store.writer.read { db in
            try String.fetchAll(db, sql: "SELECT tag FROM transaction_tag ORDER BY tag")
        }
    }

    /// Inserts a draft row with SQL, so it works on a store before the wallet columns exist
    /// (leave `walletMerchant` and `walletCard` nil there).
    func insertDraft(
        id: String,
        spokenText: String,
        walletMerchant: String? = nil,
        walletCard: String? = nil,
        in queue: DatabaseQueue
    ) throws {
        let transactionData = try JSONEncoder().encode(DraftTransactionSnapshot(makeTransaction()))
        let createdAt = StoredValue.milliseconds(Constants.date)
        try queue.write { db in
            if walletMerchant == nil, walletCard == nil {
                try db.execute(
                    sql: "INSERT INTO draft (id, transactionData, spokenText, createdAt) VALUES (?, ?, ?, ?)",
                    arguments: [id, transactionData, spokenText, createdAt]
                )
            } else {
                try db.execute(
                    sql: """
                    INSERT INTO draft (id, transactionData, spokenText, createdAt, walletMerchant, walletCard)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """,
                    arguments: [id, transactionData, spokenText, createdAt, walletMerchant, walletCard]
                )
            }
        }
    }
}
