import CoreDomain
import Foundation
import TestSupport
import TransactionsApi

/// The store's aggregates over `transactionsToReturn`, computed in memory by `TransactionRepository`'s
/// defaults for test doubles (the store computes them in SQL; SQLiteStore's tests keep the two equal).
final class MockTransactionAggregates: GetCategoryTotalsUseCase, GetAccountBalancesUseCase {
    var transactionsToReturn: [Transaction] {
        get { transactions.withValue { $0 } }
        set { transactions.withValue { $0 = newValue } }
    }
    /// Every predicate list passed to `execute(predicates:)`, in order.
    var predicatesPassed: [[TransactionPredicate]] { recordedPredicates.withValue { $0 } }

    private let transactions = Locked<[Transaction]>([])
    private let recordedPredicates = Locked<[[TransactionPredicate]]>([])

    func execute(predicates: [TransactionPredicate]) async throws -> [CategoryTotals] {
        recordedPredicates.withValue { $0.append(predicates) }
        return try await InMemoryTransactions(transactions: transactionsToReturn).getCategoryTotals(predicates: predicates)
    }

    func execute(asOf date: Date) async throws -> [String: Amount] {
        try await InMemoryTransactions(transactions: transactionsToReturn).getAccountBalances(asOf: date)
    }
}

/// A repository over a fixed list, filtered with `TransactionPredicate.matches`; only reads are used.
private struct InMemoryTransactions: TransactionRepository {
    // MARK: - Public Variables

    let transactions: [Transaction]

    func transactionsUpdates() -> AsyncStream<[Transaction]> {
        .just(transactions)
    }

    // MARK: - Public Methods

    func getTransactions() async throws -> [Transaction] { transactions }
    func getTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction] {
        try await getTransactions(predicates: [.dateInRange(from: startDate, to: endDate)])
    }
    func getTransactions(accountId: String) async throws -> [Transaction] {
        try await getTransactions(predicates: [.accountId(accountId)])
    }
    func getTransactions(categoryId: String) async throws -> [Transaction] {
        try await getTransactions(predicates: [.categoryId(categoryId)])
    }
    func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        transactions.filter { transaction in predicates.allSatisfy { $0.matches(transaction) } }
    }
    func countTransactions() async throws -> Int { transactions.count }
    func getTransaction(id: String) async throws -> Transaction? { transactions.first { $0.id == id } }
    func getTransactions(ids: [String]) async throws -> [Transaction] { transactions.filter { ids.contains($0.id) } }
    func searchTransactions(query: String) async throws -> [Transaction] {
        try await getTransactions(predicates: [.text(query)])
    }
    func createTransaction(_ transaction: Transaction) async throws {}
    func updateTransaction(_ transaction: Transaction) async throws {}
    func deleteTransaction(id: String) async throws {}
    func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws {}
}
