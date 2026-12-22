import Foundation

/// Reads and writes transactions.
public protocol TransactionRepository {
    /// Returns all transactions.
    func getTransactions() async throws -> [Transaction]

    /// Returns transactions by date range.
    func getTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction]

    /// Returns transactions by account.
    func getTransactions(accountId: String) async throws -> [Transaction]

    /// Returns transactions by category.
    func getTransactions(categoryId: String) async throws -> [Transaction]

    /// Returns transactions matching the given predicates (AND logic).
    func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction]

    /// Returns the total number of stored transactions without materializing any model objects.
    ///
    /// Maps to `SELECT COUNT(*) FROM transactions` — prefer over fetching all rows just to call `.count`.
    func countTransactions() async throws -> Int

    /// Returns transaction by ID.
    func getTransaction(id: String) async throws -> Transaction?

    /// Returns multiple transactions by their IDs in a single query.
    ///
    /// Missing ids are silently skipped; the returned order is not guaranteed to match the input
    /// (callers that need ordering should sort client-side).
    func getTransactions(ids: [String]) async throws -> [Transaction]

    /// Keyword search (`TransactionPredicate.text`).
    func searchTransactions(query: String) async throws -> [Transaction]

    /// One page of a query, newest first (everything it matches when it has no limit). Pages are
    /// keyset-based: rows inserted above a page's cursor never shift the pages after it.
    func getTransactionPage(_ query: TransactionQuery) async throws -> TransactionPage

    /// Count and per-currency income and expense of everything `predicates` match, independent of
    /// paging. Transfers add to the totals only seen from `accountId` (see `TransactionSummary`).
    func getTransactionSummary(predicates: [TransactionPredicate], relativeTo accountId: String?) async throws -> TransactionSummary

    /// Income and expense of everything `predicates` match, per category and account (see
    /// `CategoryTotals`), in `CategoryTotals.isOrdered` order.
    func getCategoryTotals(predicates: [TransactionPredicate]) async throws -> [CategoryTotals]

    /// The dates of the earliest and the latest transaction `predicates` match, or `nil` when they
    /// match none (the All time period's bounds).
    func getTransactionDateBounds(predicates: [TransactionPredicate]) async throws -> DateInterval?

    /// Returns each account's transactions balance at `date`.
    ///
    /// Transactions dated up to and including `date` count, by the rules of `Account.transactionsBalance`:
    /// top-level, non-draft transactions. An expense subtracts what it took, an income adds what it brought, and a
    /// transfer subtracts what it sent and adds what was received (the sent amount when none was stored).
    /// Accounts without such transactions are absent.
    func getAccountBalances(asOf date: Date) async throws -> [String: Amount]

    /// Follows the query's page: the current one first, then a new one whenever transactions change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled, or when the
    /// observation fails (the failure is logged and tracked). A slow reader gets the latest page.
    func pageUpdates(_ query: TransactionQuery) -> AsyncStream<TransactionPage>

    /// Follows the summary of `predicates`: the current one first, then a new one whenever transactions or
    /// accounts change.
    ///
    /// The stream ends like ``pageUpdates(_:)``'s.
    func summaryUpdates(predicates: [TransactionPredicate], relativeTo accountId: String?) -> AsyncStream<TransactionSummary>

    /// Creates a new transaction.
    func createTransaction(_ transaction: Transaction) async throws

    /// Updates an existing transaction.
    func updateTransaction(_ transaction: Transaction) async throws

    /// Deletes a transaction.
    func deleteTransaction(id: String) async throws

    /// Atomically apply a sequence of create/update/delete operations.
    ///
    /// The storage layer stages every operation and commits them together. If any step fails,
    /// no changes are persisted. Useful for saving compound entities (e.g. every part of a split)
    /// where partial success would corrupt invariants.
    ///
    /// `onProgress` is called after each operation is staged (before the final commit),
    /// with the number of operations processed so far. Safe to call from any concurrency context.
    func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws

    /// Follows every transaction: the current list first, then the new one after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func transactionsUpdates() -> AsyncStream<[Transaction]>

    /// Re-reads storage and hands the result to every reader of ``transactionsUpdates()``.
    ///
    /// Called after bulk data resets.
    func refresh() async
}

public extension TransactionRepository {
    func performBatch(_ operations: [TransactionBatchOperation]) async throws {
        try await performBatch(operations, onProgress: nil)
    }

    func refresh() async {}

    /// For test doubles: filters `getTransactions(predicates:)` in memory. The store runs these in SQL.
    func getTransactionPage(_ query: TransactionQuery) async throws -> TransactionPage {
        var rows = try await getTransactions(predicates: query.predicates).sorted { lhs, rhs in
            lhs.date != rhs.date ? lhs.date > rhs.date : lhs.id > rhs.id
        }
        if let after = query.after {
            rows = rows.filter { $0.date < after.date || ($0.date == after.date && $0.id < after.id) }
        }
        guard let limit = query.limit, rows.count > limit else { return TransactionPage(transactions: rows, next: nil) }
        let page = Array(rows.prefix(limit))
        return TransactionPage(transactions: page, next: page.last.map(TransactionCursor.init))
    }

    /// For test doubles: the bounds of `getTransactions(predicates:)` in memory. The store asks SQL.
    func getTransactionDateBounds(predicates: [TransactionPredicate]) async throws -> DateInterval? {
        let dates = try await getTransactions(predicates: predicates).map(\.date)
        guard let first = dates.min(), let last = dates.max() else { return nil }
        return DateInterval(start: first, end: last)
    }

    /// For test doubles: the count only (they know no account currencies).
    func getTransactionSummary(predicates: [TransactionPredicate], relativeTo accountId: String?) async throws -> TransactionSummary {
        TransactionSummary(count: try await getTransactions(predicates: predicates).count, totals: [])
    }

    /// For test doubles: sums `getTransactions(predicates:)` in memory. The store sums in SQL.
    func getCategoryTotals(predicates: [TransactionPredicate]) async throws -> [CategoryTotals] {
        var totals: [CategoryAccountKey: (income: Amount, expense: Amount)] = [:]
        for transaction in try await getTransactions(predicates: predicates) {
            switch transaction.type {
            case .income:
                let key = CategoryAccountKey(categoryId: transaction.categoryId, accountId: transaction.toAccountId)
                totals[key, default: (.zero, .zero)].income += transaction.toAmount
            case .expense:
                let key = CategoryAccountKey(categoryId: transaction.categoryId, accountId: transaction.fromAccountId)
                totals[key, default: (.zero, .zero)].expense += transaction.fromAmount
            case .transfer:
                continue
            }
        }
        return totals
            .map { CategoryTotals(categoryId: $0.key.categoryId, accountId: $0.key.accountId, income: $0.value.income, expense: $0.value.expense) }
            .sorted(by: CategoryTotals.isOrdered)
    }

    /// For test doubles: applies `getTransactions(predicates:)` in memory. The store sums in SQL.
    func getAccountBalances(asOf date: Date) async throws -> [String: Amount] {
        let transactions = try await getTransactions(predicates: [
            .dateInRange(from: .distantPast, to: date),
            .isDraft(false)
        ])
        var balances: [String: Amount] = [:]
        for transaction in transactions {
            switch transaction.type {
            case .expense:
                balances[transaction.fromAccountId, default: .zero] -= transaction.fromAmount
            case .income:
                balances[transaction.toAccountId, default: .zero] += transaction.toAmount
            case .transfer:
                balances[transaction.fromAccountId, default: .zero] -= transaction.fromAmount
                let received = transaction.toAmount == .zero ? transaction.fromAmount : transaction.toAmount
                balances[transaction.toAccountId, default: .zero] += received
            }
        }
        return balances
    }

    func pageUpdates(_ query: TransactionQuery) -> AsyncStream<TransactionPage> {
        AsyncStream { $0.finish() }
    }

    func summaryUpdates(predicates: [TransactionPredicate], relativeTo accountId: String?) -> AsyncStream<TransactionSummary> {
        AsyncStream { $0.finish() }
    }
}

/// A category and account pair, for summing `CategoryTotals` in memory.
private struct CategoryAccountKey: Hashable {
    let categoryId: String?
    let accountId: String
}
