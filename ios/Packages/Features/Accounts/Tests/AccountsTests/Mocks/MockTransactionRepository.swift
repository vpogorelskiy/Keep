import Combine
import CoreDomain
import Foundation

final class MockTransactionRepository: TransactionRepository, @unchecked Sendable {
    var createdTransactions: [Transaction] = []
    var updatedTransactions: [Transaction] = []
    var deletedIds: [String] = []
    var transactions: [Transaction] = []

    var transactionsPublisher: AnyPublisher<[Transaction], Never> {
        Just(transactions).eraseToAnyPublisher()
    }


    func createTransaction(_ transaction: Transaction) async throws {
        createdTransactions.append(transaction)
        transactions.append(transaction)
    }

    func getTransaction(id: String) async throws -> Transaction? {
        transactions.first { $0.id == id }
    }

    func getTransactions(ids: [String]) async throws -> [Transaction] {
        let set = Set(ids)
        return transactions.filter { set.contains($0.id) }
    }

    func getTransactions() async throws -> [Transaction] {
        transactions
    }

    func getTransactions(accountId: String) async throws -> [Transaction] {
        transactions.filter { $0.fromAccountId == accountId || $0.toAccountId == accountId }
    }

    func getTransactions(categoryId: String) async throws -> [Transaction] {
        transactions.filter { $0.categoryId == categoryId }
    }

    func getTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction] {
        transactions.filter { $0.date >= startDate && $0.date <= endDate }
    }

    func countTransactions() async throws -> Int {
        transactions.count
    }

    func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction] {
        transactions.filter { transaction in
            predicates.allSatisfy { $0.matches(transaction) }
        }
    }

    func searchTransactions(query: String) async throws -> [Transaction] {
        let lowercasedQuery = query.lowercased()
        return transactions.filter { transaction in
            transaction.notes?.lowercased().contains(lowercasedQuery) ?? false
        }
    }

    func updateTransaction(_ transaction: Transaction) async throws {
        updatedTransactions.append(transaction)
        if let index = transactions.firstIndex(where: { $0.id == transaction.id }) {
            transactions[index] = transaction
        }
    }

    func deleteTransaction(id: String) async throws {
        deletedIds.append(id)
        transactions.removeAll { $0.id == id }
    }

    func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws {
        for op in operations {
            switch op {
            case .create(let t):
                createdTransactions.append(t)
                transactions.append(t)
            case .update(let t):
                updatedTransactions.append(t)
                if let idx = transactions.firstIndex(where: { $0.id == t.id }) {
                    transactions[idx] = t
                } else {
                    transactions.append(t)
                }
            case .reassignCategory(let id, let expected, let replacement):
                if let index = transactions.firstIndex(where: { $0.id == id && $0.categoryId == expected }) {
                    transactions[index].categoryId = replacement
                }
            case .delete(let id):
                deletedIds.append(id)
                transactions.removeAll { $0.id == id }
            }
        }
    }
}
