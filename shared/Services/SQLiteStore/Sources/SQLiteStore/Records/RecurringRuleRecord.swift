import CoreDomain
import CoreUtilities
import Foundation
import GRDB

/// A row of `recurring_rule` (shared rules, synced) or `recurring_rule_local` (private rules,
/// local-only). Both tables have the same columns; the table is the rule's scope, so it isn't a
/// column. Written with plain SQL because GRDB records have one fixed table.
struct RecurringRuleRecord: Equatable {
    // MARK: - Public Variables

    /// Where a rule of each scope is stored.
    enum Table: String, CaseIterable {
        case shared = "recurring_rule"
        case `private` = "recurring_rule_local"

        // MARK: - Public Variables

        var scope: RecurringRule.Scope {
            switch self {
            case .shared: .shared
            case .private: .private
            }
        }

        /// The SQL identifier, quoted.
        var sql: String { "\"\(rawValue)\"" }

        // MARK: - Constructors

        init(scope: RecurringRule.Scope) {
            switch scope {
            case .shared: self = .shared
            case .private: self = .private
            }
        }
    }

    enum Columns: String, CaseIterable {
        case id, type, amount, accountId, categoryId, description, tags, createdBy
        case frequency, interval, startDate, endDate, generateFrom, addAutomatically, skippedDates
        case createdAt, updatedAt
    }

    var id: String
    var type: String
    var amount: Int64?
    /// NULL (Any account) only in `recurring_rule_local`: shared rules are automatic.
    var accountId: String?
    var categoryId: String
    var description: String
    var tags: [String]
    var createdBy: String?
    var frequency: String
    var interval: Int
    var startDate: String
    var endDate: String?
    var generateFrom: String
    var addAutomatically: Bool
    var skippedDates: [String]
    var createdAt: Int64
    var updatedAt: Int64

    // MARK: - Constructors

    init(row: Row) {
        id = row[Columns.id.rawValue]
        type = row[Columns.type.rawValue]
        amount = row[Columns.amount.rawValue]
        accountId = row[Columns.accountId.rawValue]
        categoryId = row[Columns.categoryId.rawValue]
        description = row[Columns.description.rawValue]
        tags = StoredValue.list(json: row[Columns.tags.rawValue])
        createdBy = row[Columns.createdBy.rawValue]
        frequency = row[Columns.frequency.rawValue]
        interval = row[Columns.interval.rawValue]
        startDate = row[Columns.startDate.rawValue]
        endDate = row[Columns.endDate.rawValue]
        generateFrom = row[Columns.generateFrom.rawValue]
        addAutomatically = row[Columns.addAutomatically.rawValue]
        skippedDates = StoredValue.list(json: row[Columns.skippedDates.rawValue])
        createdAt = row[Columns.createdAt.rawValue]
        updatedAt = row[Columns.updatedAt.rawValue]
    }

    init(_ domain: RecurringRule) {
        id = domain.id
        type = domain.type.storedValue
        amount = domain.amount?.rawValue
        accountId = domain.accountId
        categoryId = domain.categoryId
        description = domain.description
        tags = domain.tags
        createdBy = domain.createdBy
        frequency = domain.frequency.storedValue
        interval = domain.interval
        // Unreadable days (a rule from a damaged or newer file) are written back as they came.
        startDate = domain.storedValue(of: .startDate) ?? domain.startDate.stringValue
        endDate = domain.storedValue(of: .endDate)
        generateFrom = domain.storedValue(of: .generateFrom) ?? domain.generateFrom.stringValue
        addAutomatically = domain.addAutomatically
        skippedDates = domain.skippedDates.sorted().map(\.stringValue)
        createdAt = StoredValue.milliseconds(domain.createdAt)
        updatedAt = StoredValue.milliseconds(domain.updatedAt)
    }

    // MARK: - Public Methods

    /// A day that doesn't parse loads as unsupported, with the stored string kept
    /// (`RecurringRule.unreadableDays`), so the rule is still listed and can be deleted.
    func toDomain(scope: RecurringRule.Scope) -> RecurringRule {
        let createdAt = StoredValue.date(milliseconds: createdAt)
        let days = RecurringRule.StoredDays(
            startDate: startDate,
            endDate: endDate,
            generateFrom: generateFrom,
            createdAt: createdAt
        )
        if !days.unreadable.isEmpty {
            Logger.shared.info("[RecurringRuleRecord] Rule \(id) in \(Table(scope: scope).rawValue) has unreadable days \(days.unreadable); loaded as unsupported")
        }
        // Like the document's form: a skipped day only stops generation, so a bad one is dropped.
        let parsedSkippedDates = skippedDates.compactMap(CalendarDay.init(string:))
        if parsedSkippedDates.count != skippedDates.count {
            let dropped = skippedDates.filter { CalendarDay(string: $0) == nil }
            Logger.shared.warning("[RecurringRuleRecord] Rule \(id) in \(Table(scope: scope).rawValue): dropped unreadable skipped days \(dropped)")
        }
        return RecurringRule(
            id: id,
            scope: scope,
            type: RecurringRuleType(storedValue: type),
            amount: amount.map(Amount.init(rawValue:)),
            accountId: accountId,
            categoryId: categoryId,
            description: description,
            tags: tags,
            createdBy: createdBy,
            frequency: RecurrenceFrequency(storedValue: frequency),
            interval: interval,
            startDate: days.startDate,
            endDate: days.endDate,
            generateFrom: days.generateFrom,
            addAutomatically: addAutomatically,
            skippedDates: Set(parsedSkippedDates),
            createdAt: createdAt,
            updatedAt: StoredValue.date(milliseconds: updatedAt),
            unreadableDays: days.unreadable
        )
    }

    /// Logs the skipped days a rule read from the document dropped (`RecurringRule.droppedSkippedDays`).
    static func logDroppedSkippedDays(of rule: RecurringRule) {
        guard !rule.droppedSkippedDays.isEmpty else { return }
        Logger.shared.warning("[RecurringRuleRecord] Shared rule \(rule.id): dropped unreadable skipped days \(rule.droppedSkippedDays) from the document")
    }

    /// Inserts the row into `table`, or replaces the row with the same id.
    func upsert(into table: Table, _ db: Database) throws {
        let columns = Columns.allCases.map { "\"\($0.rawValue)\"" }.joined(separator: ", ")
        let placeholders = Array(repeating: "?", count: Columns.allCases.count).joined(separator: ", ")
        try db.execute(
            sql: "INSERT OR REPLACE INTO \(table.sql) (\(columns)) VALUES (\(placeholders))",
            arguments: StatementArguments(databaseValues)
        )
    }

    /// The row with `id` in `table`.
    static func fetchOne(
        _ db: Database,
        table: Table,
        id: String
    ) throws -> RecurringRuleRecord? {
        try Row.fetchOne(db, sql: "SELECT * FROM \(table.sql) WHERE id = ?", arguments: [id]).map(Self.init(row:))
    }

    /// Every row of `table`, in the order the rules were created.
    static func fetchAll(_ db: Database, table: Table) throws -> [RecurringRuleRecord] {
        try Row.fetchAll(db, sql: "SELECT * FROM \(table.sql) ORDER BY createdAt, id").map(Self.init(row:))
    }

    /// Every rule of `table`, oldest first. One with unreadable days loads as unsupported.
    static func fetchRules(_ db: Database, table: Table) throws -> [RecurringRule] {
        try fetchAll(db, table: table).map { $0.toDomain(scope: table.scope) }
    }

    static func exists(
        _ db: Database,
        table: Table,
        id: String
    ) throws -> Bool {
        try Bool.fetchOne(db, sql: "SELECT EXISTS(SELECT 1 FROM \(table.sql) WHERE id = ?)", arguments: [id]) ?? false
    }

    @discardableResult
    static func delete(
        _ db: Database,
        table: Table,
        ids: [String]
    ) throws -> Int {
        guard !ids.isEmpty else { return 0 }
        let placeholders = Array(repeating: "?", count: ids.count).joined(separator: ", ")
        try db.execute(sql: "DELETE FROM \(table.sql) WHERE id IN (\(placeholders))", arguments: StatementArguments(ids))
        return db.changesCount
    }

    @discardableResult
    static func deleteAll(_ db: Database, table: Table) throws -> Int {
        try db.execute(sql: "DELETE FROM \(table.sql)")
        return db.changesCount
    }
}

// MARK: - Private Methods

private extension RecurringRuleRecord {
    /// In `Columns` order.
    var databaseValues: [DatabaseValueConvertible?] {
        [
            id, type, amount, accountId, categoryId, description, StoredValue.json(tags), createdBy,
            frequency, interval, startDate, endDate, generateFrom, addAutomatically,
            StoredValue.json(skippedDates), createdAt, updatedAt
        ]
    }
}
