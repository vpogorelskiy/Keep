import CoreDomain
import Foundation
import GRDB

/// The transaction reads the repositories run: filtered lists and pages, the summary that goes with
/// them, and account balances. Each takes the `Database` of a read the caller already holds, so
/// several of them can share one snapshot.
enum TransactionQueries {
    // MARK: - Public Methods

    /// Everything the query matches, or one page of it (see `TransactionQuery`).
    static func page(_ query: TransactionQuery, in db: Database) throws -> TransactionPage {
        var filter = TransactionFilter(query.predicates)
        if let after = query.after {
            filter.add(after: after)
        }
        guard let limit = query.limit else {
            return TransactionPage(transactions: try fetch(filter, limit: nil, in: db), next: nil)
        }

        var rows = try fetch(filter, limit: limit + 1, in: db)
        var hasMore = rows.count > limit
        if hasMore {
            rows.removeLast()
        }
        if hasMore, let calendar = query.completingDayIn, let last = rows.last {
            var restOfDay = TransactionFilter(query.predicates)
            restOfDay.add(after: TransactionCursor(last))
            restOfDay.add("t.date >= ?", [StoredValue.milliseconds(calendar.startOfDay(for: last.date))])
            rows += try fetch(restOfDay, limit: nil, in: db)
            hasMore = try exists(query.predicates, after: rows.last.map(TransactionCursor.init), in: db)
        }
        return TransactionPage(transactions: rows, next: hasMore ? rows.last.map(TransactionCursor.init) : nil)
    }

    static func count(_ predicates: [TransactionPredicate], in db: Database) throws -> Int {
        let filter = TransactionFilter(predicates)
        return try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \"transaction\" t WHERE \(filter.sql)", arguments: filter.arguments) ?? 0
    }

    /// The earliest and latest `date` of what `predicates` match (one indexed MIN/MAX scan), or `nil`
    /// when nothing matches.
    static func dateBounds(_ predicates: [TransactionPredicate], in db: Database) throws -> DateInterval? {
        let filter = TransactionFilter(predicates)
        let sql = "SELECT MIN(t.date), MAX(t.date) FROM \"transaction\" t WHERE \(filter.sql)"
        guard let row = try Row.fetchOne(db, sql: sql, arguments: filter.arguments),
              let first: Int64 = row[0],
              let last: Int64 = row[1] else { return nil }
        return DateInterval(start: StoredValue.date(milliseconds: first), end: StoredValue.date(milliseconds: last))
    }

    /// Returns the count and per-currency totals of what `predicates` match.
    ///
    /// The rules are those of ``TransactionSummary``. A transfer into `accountId` adds its received amount,
    /// or the sent amount when none was stored.
    static func summary(
        _ predicates: [TransactionPredicate],
        relativeTo accountId: String?,
        in db: Database
    ) throws -> TransactionSummary {
        let filter = TransactionFilter(predicates)
        let count = try count(predicates, in: db)
        let from = "FROM \"transaction\" t WHERE (\(filter.sql))"
        var legs = [
            "SELECT t.toAccountId AS accountId, t.toAmount AS income, 0 AS expense \(from) AND t.type = 'income'",
            "SELECT t.fromAccountId, 0, t.fromAmount \(from) AND t.type = 'expense'"
        ]
        var arguments = filter.arguments + filter.arguments
        if let accountId {
            legs.append("SELECT t.fromAccountId, 0, t.fromAmount \(from) AND t.type = 'transfer' AND t.fromAccountId = ?")
            arguments += filter.arguments + [accountId]
            legs.append("SELECT t.toAccountId, \(Constants.receivedAmountSQL), 0 \(from) AND t.type = 'transfer' AND t.toAccountId = ? AND t.fromAccountId <> ?")
            arguments += filter.arguments + [accountId, accountId]
        }
        let sql = """
            SELECT a.currencyCode, SUM(l.income), SUM(l.expense)
            FROM (\(legs.joined(separator: " UNION ALL "))) l
            LEFT JOIN account a ON a.id = l.accountId
            GROUP BY a.currencyCode
            ORDER BY a.currencyCode
            """
        let rows = try Row.fetchAll(db, sql: sql, arguments: arguments)
        let totals = rows.map { row in
            TransactionSummary.CurrencyTotals(
                currencyCode: row[0],
                income: Amount(rawValue: row[1]),
                expense: Amount(rawValue: row[2])
            )
        }
        return TransactionSummary(count: count, totals: totals)
    }

    /// Returns the income and expense of what `predicates` match, per category and account.
    ///
    /// The rules are those of ``CategoryTotals``, and the result is in `CategoryTotals.isOrdered` order.
    /// Ids are ASCII, so SQLite's byte order agrees with Swift's.
    static func categoryTotals(_ predicates: [TransactionPredicate], in db: Database) throws -> [CategoryTotals] {
        let filter = TransactionFilter(predicates)
        let sql = """
            SELECT t.categoryId,
                   CASE t.type WHEN 'income' THEN t.toAccountId ELSE t.fromAccountId END AS accountId,
                   SUM(CASE t.type WHEN 'income' THEN t.toAmount ELSE 0 END),
                   SUM(CASE t.type WHEN 'expense' THEN t.fromAmount ELSE 0 END)
            FROM "transaction" t
            WHERE (\(filter.sql)) AND t.type IN ('income', 'expense')
            GROUP BY t.categoryId, accountId
            ORDER BY t.categoryId IS NOT NULL, t.categoryId, accountId
            """
        return try Row.fetchAll(db, sql: sql, arguments: filter.arguments).map { row in
            CategoryTotals(
                categoryId: row[0],
                accountId: row[1],
                income: Amount(rawValue: row[2]),
                expense: Amount(rawValue: row[3])
            )
        }
    }

    /// Returns every account's balance from its transactions.
    ///
    /// Every non-draft row counts, and each part of a split counts on its own. An expense subtracts what
    /// it took, an income adds what it brought, and a transfer subtracts what it sent and adds what was
    /// received, or the sent amount when none was stored. With `date`, only transactions up to it count.
    /// Accounts without transactions are absent.
    static func balances(asOf date: Date? = nil, in db: Database) throws -> [String: Amount] {
        let dateClause = date == nil ? "" : " AND date <= ?"
        let dateArguments: StatementArguments = date.map { [StoredValue.milliseconds($0)] } ?? []
        let sql = """
            SELECT accountId, SUM(delta) FROM (
                SELECT fromAccountId AS accountId, -fromAmount AS delta FROM "transaction"
                WHERE isDraft = 0 AND type IN ('expense', 'transfer')\(dateClause)
                UNION ALL
                SELECT toAccountId, CASE WHEN type = 'transfer' AND toAmount = 0 THEN fromAmount ELSE toAmount END
                FROM "transaction"
                WHERE isDraft = 0 AND type IN ('income', 'transfer')\(dateClause)
            )
            GROUP BY accountId
            """
        let rows = try Row.fetchAll(db, sql: sql, arguments: dateArguments + dateArguments)
        return Dictionary(uniqueKeysWithValues: rows.map { row in
            (row[0] as String, Amount(rawValue: row[1]))
        })
    }

    // MARK: - Constants

    private enum Constants {
        static let order = "ORDER BY t.date DESC, t.id DESC"
        static let receivedAmountSQL = "CASE WHEN t.toAmount = 0 THEN t.fromAmount ELSE t.toAmount END"
    }
}

// MARK: - Private Methods

private extension TransactionQueries {
    static func fetch(_ filter: TransactionFilter, limit: Int?, in db: Database) throws -> [Transaction] {
        var sql = "SELECT t.* FROM \"transaction\" t WHERE \(filter.sql) \(Constants.order)"
        var arguments = filter.arguments
        if let limit {
            sql += " LIMIT ?"
            arguments += [limit]
        }
        return try TransactionRecord.fetchAll(db, sql: sql, arguments: arguments).map { $0.toDomain() }
    }

    static func exists(_ predicates: [TransactionPredicate], after cursor: TransactionCursor?, in db: Database) throws -> Bool {
        var filter = TransactionFilter(predicates)
        if let cursor {
            filter.add(after: cursor)
        }
        return try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM \"transaction\" t WHERE \(filter.sql))", arguments: filter.arguments) ?? false
    }
}
