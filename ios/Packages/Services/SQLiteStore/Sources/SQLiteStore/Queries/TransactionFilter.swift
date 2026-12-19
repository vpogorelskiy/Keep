import CoreDomain
import Foundation
import GRDB

/// A WHERE clause over `"transaction" t` built from `TransactionPredicate`s.
///
/// Every case becomes SQL. Predicates combine with AND, and the values inside one predicate with OR. The
/// result must equal ``TransactionPredicate/matches(_:)`` (`TransactionFilterParityTests`), except that
/// `.text` also matches account and category names.
struct TransactionFilter {
    // MARK: - Public Variables

    private(set) var clauses: [String] = []
    private(set) var arguments = StatementArguments()

    /// The clauses joined with AND; `1` (true) when there are none.
    var sql: String {
        clauses.isEmpty ? Constants.matchAll : clauses.map { "(\($0))" }.joined(separator: " AND ")
    }

    // MARK: - Constructors

    init(_ predicates: [TransactionPredicate] = []) {
        for predicate in predicates {
            add(predicate)
        }
    }

    // MARK: - Public Methods

    mutating func add(_ clause: String, _ values: StatementArguments = []) {
        clauses.append(clause)
        arguments += values
    }

    /// Rows after `cursor` in the newest-first order (`date DESC, id DESC`).
    mutating func add(after cursor: TransactionCursor) {
        let date = StoredValue.milliseconds(cursor.date)
        add("t.date < ? OR (t.date = ? AND t.id < ?)", [date, date, cursor.id])
    }

    // One case per predicate; splitting the switch would only hide the mapping.
    // swiftlint:disable:next cyclomatic_complexity
    mutating func add(_ predicate: TransactionPredicate) {
        switch predicate {
        case .transactionId(let id): add("t.id = ?", [id])
        case let .dateInRange(from, to): add("t.date BETWEEN ? AND ?", [StoredValue.milliseconds(from), StoredValue.milliseconds(to)])
        case .accountId(let id): add("t.fromAccountId = ? OR t.toAccountId = ?", [id, id])
        case .categoryId(let id): add("t.categoryId = ?", [id])
        case .categoryIdIn(let ids): add(column: "t.categoryId", in: ids.sorted())
        case .transactionType(let type): add("t.type = ?", [type.rawValue])
        case .transactionTypes(let types): add(column: "t.type", in: types.map(\.rawValue).sorted())
        case .isDraft(let value): add("t.isDraft = ?", [value])
        case .groupId(let id): add("t.groupId = ?", [id])
        case .tagContains(let tag): add("EXISTS (SELECT 1 FROM transaction_tag tt WHERE tt.transactionId = t.id AND tt.tag = ?)", [tag])
        case .text(let query): add(searchTerm: TransactionSearchText.term(query))
        case let .amountRange(min, max): add(amountMin: min, max: max)
        }
    }

    // MARK: - Constants

    /// The transaction's `Amount` as `Transaction.amount` defines it.
    static let amountSQL = "(CASE t.type WHEN 'income' THEN t.toAmount ELSE t.fromAmount END)"

    private enum Constants {
        static let matchAll = "1"
        static let matchNone = "0"
        static let minimumFTSLength = 3
    }
}

// MARK: - Private Methods

private extension TransactionFilter {
    mutating func add(column: String, in values: [String]) {
        guard !values.isEmpty else {
            add(Constants.matchNone)
            return
        }
        let placeholders = Array(repeating: "?", count: values.count).joined(separator: ", ")
        add("\(column) IN (\(placeholders))", StatementArguments(values))
    }

    mutating func add(amountMin min: Amount?, max: Amount?) {
        if let min {
            add("\(Self.amountSQL) >= ?", [min.rawValue])
        }
        if let max {
            add("\(Self.amountSQL) <= ?", [max.rawValue])
        }
    }

    /// Matches the folded term in the transaction's own text, or in the name of one of its accounts or its
    /// category.
    ///
    /// Terms of 3 or more characters use the FTS5 trigram index. Shorter ones use LIKE, which trigrams
    /// can't match. `fold()` is registered by `LocalStore`.
    mutating func add(searchTerm term: String) {
        guard !term.isEmpty else { return }
        let like = "%\(Self.escapedForLike(term))%"
        let ownText: String
        var values: StatementArguments
        if term.unicodeScalars.count >= Constants.minimumFTSLength {
            ownText = "t.rowid IN (SELECT rowid FROM transaction_fts WHERE transaction_fts MATCH ?)"
            values = [Self.ftsPhrase(term)]
        } else {
            ownText = "t.searchText LIKE ? ESCAPE '\\'"
            values = [like]
        }
        let accountIds = "SELECT id FROM account WHERE fold(name) LIKE ? ESCAPE '\\'"
        let categoryIds = "SELECT id FROM category WHERE fold(name) LIKE ? ESCAPE '\\'"
        values += [like, like, like]
        add("\(ownText) OR t.fromAccountId IN (\(accountIds)) OR t.toAccountId IN (\(accountIds)) OR t.categoryId IN (\(categoryIds))", values)
    }

    static func escapedForLike(_ term: String) -> String {
        term.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    /// The term as one FTS5 phrase, so operators and punctuation in it are plain text.
    static func ftsPhrase(_ term: String) -> String {
        "\"\(term.replacingOccurrences(of: "\"", with: "\"\""))\""
    }
}
