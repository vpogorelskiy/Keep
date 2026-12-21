#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation

/// A `TransactionRepository` over a fixed list, filtered with `TransactionPredicate.matches`. Its
/// aggregates are the protocol's in-memory defaults (what test doubles get), so the store's SQL can
/// be checked against them.
final class InMemoryTransactionRepository: TransactionRepository {
    // MARK: - Public Variables

    var transactionsPublisher: AnyPublisher<[Transaction], Never> {
        Just(transactions).eraseToAnyPublisher()
    }

    // MARK: - Constructors

    init(_ transactions: [Transaction]) {
        self.transactions = transactions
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

    // MARK: - Private Variables

    private let transactions: [Transaction]
}
