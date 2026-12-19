import GRDB

/// The store's schema history. Each migration runs once, in order, and is never edited after it
/// ships; a change is a new migration with its own test in `LocalStoreMigratorTests`.
///
/// Two kinds of tables (ADR 0039):
/// - **Synced** (`transaction`, `transaction_tag`, `account`, `category`, `recurring_rule`, `budget_line`,
///   `merchant_category`)
///   mirror the document. A migration may drop and recreate them instead of converting rows, but then it must
///   empty all of them: an empty store is what makes the next launch rebuild it from the document.
/// - **Local-only** (`favorite`, `tag`, `draft`, `recurring_rule_local`, `recurring_reminder`) exist
///   only here, so their migrations must keep every row.
///
/// Column formats: dates are INTEGER milliseconds since 1970 (the document's precision), money is
/// INTEGER `Amount.rawValue`, booleans INTEGER 0/1, string lists a JSON array in TEXT, calendar days
/// (`CalendarDay`) TEXT `yyyy-MM-dd`.
enum LocalStoreMigrator {
    // MARK: - Public Variables

    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration(Migration.v1.rawValue, migrate: createV1)
        migrator.registerMigration(Migration.v2.rawValue, migrate: dropTransactionProjectIdV2)
        migrator.registerMigration(Migration.v3.rawValue, migrate: addDraftWalletColumnsV3)
        migrator.registerMigration(Migration.v4.rawValue, migrate: addMerchantCategoryTableV4)
        migrator.registerMigration(Migration.v5.rawValue, migrate: splitGroupIdV5)
        return migrator
    }

    enum Migration: String, CaseIterable {
        case v1
        /// Drops `transaction.projectId`: projects were removed from the app and the format (ADR 0047).
        case v2
        /// Apple Pay drafts: the Wallet merchant and card on `draft`.
        case v3
        /// Merchant → category mappings: the synced `merchant_category` table, and a rebuild
        /// of every synced table from the document.
        case v4
        /// Splits without a parent record (ADR 0067): `transaction.parentId` becomes
        /// `groupId`, `childrenIds` goes, and every synced table is rebuilt from the document.
        case v5
    }
}

// MARK: - Private Methods

private extension LocalStoreMigrator {
    /// A split is its parts, which share a `groupId`; there is no parent row any more (ADR 0067). The
    /// column is renamed, `childrenIds` and the indexes on `parentId` go, and the synced tables are
    /// emptied so the next open fills them from the document under the new model. Local-only tables
    /// keep every row.
    static func splitGroupIdV5(_ db: Database) throws {
        try db.execute(sql: """
            DROP INDEX transaction_top_level_date;
            DROP INDEX transaction_parent;
            ALTER TABLE "transaction" RENAME COLUMN parentId TO groupId;
            ALTER TABLE "transaction" DROP COLUMN childrenIds;
            CREATE INDEX transaction_group ON "transaction"(groupId);
            """)
        // Migrations run with foreign keys off, so `transaction_tag` doesn't cascade: it is emptied first.
        // The search index follows `transaction` through its triggers.
        let syncedTables = [
            "transaction_tag", "transaction", "account", "category", "recurring_rule", "budget_line", "merchant_category"
        ]
        for table in syncedTables {
            try db.execute(sql: "DELETE FROM \"\(table)\"")
        }
    }

    /// The synced table of `MerchantCategory` (ADR 0053). No foreign key to `category`: a mapping
    /// outlives its category (it reads as no mapping, and Undo of the delete brings it back).
    ///
    /// A device on an older build ignores the document's `MerchantCategory` map but still records the
    /// document versions as reflected, so applying only later changes would never bring in mappings
    /// that arrived before this migration. The synced tables are emptied instead: an empty store is
    /// filled from the whole document at the next open. Local-only tables keep every row.
    static func addMerchantCategoryTableV4(_ db: Database) throws {
        try db.create(table: "merchant_category") { table in
            table.primaryKey("id", .text)
            table.column("merchant", .text).notNull()
            table.column("categoryId", .text).notNull()
        }
        // Migrations run with foreign keys off, so `transaction_tag` doesn't cascade: it is emptied first.
        // The search index follows `transaction` through its triggers.
        for table in ["transaction_tag", "transaction", "account", "category", "recurring_rule", "budget_line"] {
            try db.execute(sql: "DELETE FROM \"\(table)\"")
        }
    }

    /// Two nullable columns on the local-only `draft` table; every row stays, NULL for drafts made
    /// before (Siri, recurring rules).
    ///
    /// TestFlight builds 0.9 (17) and (18) added these columns as their own `v2`, before the
    /// `projectId` removal took `v2` on main. On those devices GRDB sees `v2` as done, so it skipped dropping
    /// `transaction.projectId` and the columns already exist: add only what is missing and drop the
    /// leftover column, so every device ends with the same schema.
    static func addDraftWalletColumnsV3(_ db: Database) throws {
        let draftColumns = Set(try db.columns(in: "draft").map(\.name))
        let missing = ["walletMerchant", "walletCard"].filter { !draftColumns.contains($0) }
        if !missing.isEmpty {
            try db.alter(table: "draft") { table in
                for column in missing {
                    table.add(column: column, .text)
                }
            }
        }
        if try db.columns(in: "transaction").contains(where: { $0.name == "projectId" }) {
            try dropTransactionProjectIdV2(db)
        }
    }

    static func createV1(_ db: Database) throws {
        try createAccountTableV1(db)
        try createCategoryTableV1(db)
        try createTransactionTablesV1(db)
        try createTransactionSearchV1(db)
        try createLocalTablesV1(db)
        try createRecurringTablesV1(db)
        try createBudgetLineTableV1(db)
    }

    static func createAccountTableV1(_ db: Database) throws {
        try db.create(table: "account") { table in
            table.primaryKey("id", .text)
            table.column("name", .text).notNull()
            table.column("type", .text).notNull()
            table.column("currencyCode", .text).notNull()
            table.column("initialBalance", .integer).notNull()
            table.column("isIncludedInTotal", .boolean).notNull()
            table.column("icon", .text)
            table.column("color", .text)
            table.column("createdAt", .integer).notNull()
            table.column("updatedAt", .integer).notNull()
        }
    }

    static func createCategoryTableV1(_ db: Database) throws {
        try db.create(table: "category") { table in
            table.primaryKey("id", .text)
            table.column("name", .text).notNull()
            table.column("parentCategoryId", .text)
            table.column("icon", .text)
            table.column("type", .text).notNull()
        }
    }

    static func createTransactionTablesV1(_ db: Database) throws {
        // No foreign keys to accounts or categories: the document can reference
        // entities that are gone, and ReferenceRepair decides what to show.
        try db.create(table: "transaction") { table in
            table.primaryKey("id", .text)
            table.column("type", .text).notNull()
            table.column("fromAmount", .integer).notNull()
            table.column("toAmount", .integer).notNull()
            table.column("fromAccountId", .text).notNull()
            table.column("toAccountId", .text).notNull()
            table.column("categoryId", .text)
            table.column("projectId", .text)
            table.column("description", .text)
            table.column("notes", .text)
            table.column("date", .integer).notNull()
            table.column("tags", .text).notNull()
            table.column("isDraft", .boolean).notNull()
            table.column("createdBy", .text)
            table.column("parentId", .text)
            table.column("childrenIds", .text).notNull()
            table.column("createdAt", .integer).notNull()
            table.column("updatedAt", .integer).notNull()
            // Description, notes, tags and amounts, folded for case and diacritics (TransactionSearchText).
            table.column("searchText", .text).notNull()
        }
        try db.execute(sql: """
            CREATE INDEX transaction_date ON "transaction"(date DESC, id DESC);
            CREATE INDEX transaction_top_level_date ON "transaction"(date DESC, id DESC) WHERE parentId IS NULL;
            CREATE INDEX transaction_from_account ON "transaction"(fromAccountId, date);
            CREATE INDEX transaction_to_account ON "transaction"(toAccountId, date);
            CREATE INDEX transaction_category ON "transaction"(categoryId, date);
            CREATE INDEX transaction_parent ON "transaction"(parentId);
            """)

        // One row per tag of a transaction, exactly as written to the document, for tag filters and counts.
        try db.create(table: "transaction_tag", options: .withoutRowID) { table in
            table.column("transactionId", .text).notNull().references("transaction", column: "id", onDelete: .cascade)
            table.column("tag", .text).notNull()
            table.primaryKey(["transactionId", "tag"])
        }
        try db.create(index: "transaction_tag_tag", on: "transaction_tag", columns: ["tag"])
    }

    static func createTransactionSearchV1(_ db: Database) throws {
        // Keyword search: substrings of 3+ characters through the trigram tokenizer, kept in step
        // with `searchText` by triggers. Shorter queries use LIKE on the column.
        try db.execute(sql: """
            CREATE VIRTUAL TABLE transaction_fts USING fts5(
                searchText, content='transaction', content_rowid='rowid', tokenize='trigram'
            );
            CREATE TRIGGER transaction_fts_insert AFTER INSERT ON "transaction" BEGIN
                INSERT INTO transaction_fts(rowid, searchText) VALUES (new.rowid, new.searchText);
            END;
            CREATE TRIGGER transaction_fts_delete AFTER DELETE ON "transaction" BEGIN
                INSERT INTO transaction_fts(transaction_fts, rowid, searchText) VALUES ('delete', old.rowid, old.searchText);
            END;
            CREATE TRIGGER transaction_fts_update AFTER UPDATE OF searchText ON "transaction" BEGIN
                INSERT INTO transaction_fts(transaction_fts, rowid, searchText) VALUES ('delete', old.rowid, old.searchText);
                INSERT INTO transaction_fts(rowid, searchText) VALUES (new.rowid, new.searchText);
            END;
            """)
    }

    /// The budget plan's lines (ADR 0042). No foreign key to `category`: a line can outlive its
    /// category on another device, and the Budgets feature hides such lines.
    static func createBudgetLineTableV1(_ db: Database) throws {
        try db.create(table: "budget_line") { table in
            table.primaryKey("id", .text)
            table.column("kind", .text).notNull()
            table.column("categoryId", .text)
            table.column("amount", .integer).notNull()
            table.column("currencyCode", .text).notNull()
        }
    }

    static func createLocalTablesV1(_ db: Database) throws {
        try db.create(table: "favorite") { table in
            table.primaryKey("id", .text)
            table.column("type", .text).notNull()
            table.column("amount", .integer)
            table.column("accountId", .text).notNull()
            table.column("toAccountId", .text)
            table.column("categoryId", .text)
            table.column("description", .text)
            table.column("color", .text)
            table.column("tags", .text).notNull()
            table.column("sortOrder", .integer).notNull()
            table.column("createdAt", .integer).notNull()
            table.column("updatedAt", .integer).notNull()
        }

        // Tags created on this device that no transaction uses yet; used tags come from transaction_tag.
        try db.create(table: "tag") { table in
            table.primaryKey("name", .text)
            table.column("createdAt", .integer).notNull()
        }

        // Drafts waiting for review, only on this device (ADR 0037). The transaction is one encoded
        // value (DraftTransactionSnapshot) because a draft is only ever read whole.
        try db.create(table: "draft") { table in
            table.primaryKey("id", .text)
            table.column("transactionData", .blob).notNull()
            table.column("spokenText", .text).notNull()
            table.column("pendingInterpretation", .blob)
            table.column("createdAt", .integer).notNull()
            // The occurrence of a recurring rule the draft stands for; both NULL for Siri drafts.
            table.column("recurringRuleId", .text)
            table.column("occurrenceDay", .text)
        }
        try db.create(index: "draft_recurring_rule", on: "draft", columns: ["recurringRuleId"])
    }

    /// Recurring rules in two tables with the same columns, plus this device's reminder settings per rule.
    ///
    /// Shared rules mirror the document's `RecurringRule` collection and are rebuilt with it. Private rules
    /// exist only here and are kept. Only private (draft) rules may have Any account, so `accountId` is
    /// nullable in that table alone.
    static func createRecurringTablesV1(_ db: Database) throws {
        for name in ["recurring_rule", "recurring_rule_local"] {
            try db.create(table: name) { table in
                table.primaryKey("id", .text)
                table.column("type", .text).notNull()
                // NULL: Any amount.
                table.column("amount", .integer)
                let accountId = table.column("accountId", .text)
                if name == "recurring_rule" {
                    accountId.notNull()
                }
                table.column("categoryId", .text).notNull()
                table.column("description", .text).notNull()
                table.column("tags", .text).notNull()
                table.column("createdBy", .text)
                table.column("frequency", .text).notNull()
                table.column("interval", .integer).notNull()
                table.column("startDate", .text).notNull()
                table.column("endDate", .text)
                table.column("generateFrom", .text).notNull()
                table.column("addAutomatically", .boolean).notNull()
                table.column("skippedDates", .text).notNull()
                table.column("createdAt", .integer).notNull()
                table.column("updatedAt", .integer).notNull()
            }
        }

        try db.create(table: "recurring_reminder") { table in
            table.primaryKey("ruleId", .text)
            table.column("isEnabled", .boolean).notNull()
            // Minutes after local midnight.
            table.column("timeMinutes", .integer).notNull()
        }
    }

    /// Projects are gone (ADR 0047). Rows stay with their other values: `DROP COLUMN` keeps each row's
    /// rowid, so the search index (`transaction_fts`, keyed by rowid) stays in step.
    static func dropTransactionProjectIdV2(_ db: Database) throws {
        try db.alter(table: "transaction") { table in
            table.drop(column: "projectId")
        }
    }
}
