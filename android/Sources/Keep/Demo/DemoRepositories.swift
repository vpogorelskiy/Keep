import CoreDomain
import Foundation
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif

/// Transactions kept in memory, standing in for the store until the app links one.
final class DemoTransactionRepository: TransactionRepository, @unchecked Sendable {
    // MARK: - Public Variables

    var transactionsPublisher: AnyPublisher<[CoreDomain.Transaction], Never> {
        subject.eraseToAnyPublisher()
    }

    // MARK: - Constructors

    init(
        transactions: [CoreDomain.Transaction],
        accounts: [Account]
    ) {
        subject = CurrentValueSubject(transactions)
        currencyByAccount = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0.currencyCode) })
    }

    // MARK: - Public Methods

    func replaceAll(with transactions: [CoreDomain.Transaction]) {
        subject.send(transactions)
    }

    func getTransactions() async throws -> [CoreDomain.Transaction] {
        subject.value
    }

    func getTransactions(from startDate: Date, to endDate: Date) async throws -> [CoreDomain.Transaction] {
        matching([.dateInRange(from: startDate, to: endDate)])
    }

    func getTransactions(accountId: String) async throws -> [CoreDomain.Transaction] {
        matching([.accountId(accountId)])
    }

    func getTransactions(categoryId: String) async throws -> [CoreDomain.Transaction] {
        matching([.categoryId(categoryId)])
    }

    func getTransactions(predicates: [TransactionPredicate]) async throws -> [CoreDomain.Transaction] {
        matching(predicates)
    }

    func countTransactions() async throws -> Int {
        subject.value.count
    }

    func getTransaction(id: String) async throws -> CoreDomain.Transaction? {
        subject.value.first { $0.id == id }
    }

    func getTransactions(ids: [String]) async throws -> [CoreDomain.Transaction] {
        let wanted = Set(ids)
        return subject.value.filter { wanted.contains($0.id) }
    }

    func searchTransactions(query: String) async throws -> [CoreDomain.Transaction] {
        matching([.text(query)])
    }

    func getTransactionSummary(
        predicates: [TransactionPredicate],
        relativeTo accountId: String?
    ) async throws -> TransactionSummary {
        let found = matching(predicates)
        var totals: [String: (income: Amount, expense: Amount)] = [:]
        for transaction in found {
            switch transaction.type {
            case .income:
                totals[currency(transaction.toAccountId), default: (.zero, .zero)].income += transaction.toAmount
            case .expense:
                totals[currency(transaction.fromAccountId), default: (.zero, .zero)].expense += transaction.fromAmount
            case .transfer:
                if accountId == transaction.fromAccountId {
                    totals[currency(transaction.fromAccountId), default: (.zero, .zero)].expense += transaction.fromAmount
                } else if accountId == transaction.toAccountId {
                    totals[currency(transaction.toAccountId), default: (.zero, .zero)].income += transaction.toAmount
                }
            }
        }
        return TransactionSummary(
            count: found.count,
            totals: totals.sorted { $0.key < $1.key }.map {
                TransactionSummary.CurrencyTotals(currencyCode: $0.key, income: $0.value.income, expense: $0.value.expense)
            }
        )
    }

    func createTransaction(_ transaction: CoreDomain.Transaction) async throws {
        subject.send(subject.value + [transaction])
    }

    func updateTransaction(_ transaction: CoreDomain.Transaction) async throws {
        subject.send(subject.value.map { $0.id == transaction.id ? transaction : $0 })
    }

    func deleteTransaction(id: String) async throws {
        subject.send(subject.value.filter { $0.id != id })
    }

    func performBatch(
        _ operations: [TransactionBatchOperation],
        onProgress: (@Sendable (Int, Int) -> Void)?
    ) async throws {
        for operation in operations {
            switch operation {
            case .create(let transaction):
                try await createTransaction(transaction)
            case .update(let transaction):
                try await updateTransaction(transaction)
            case .delete(let id):
                try await deleteTransaction(id: id)
            case .reassignCategory(let id, let expected, let replacement):
                if var transaction = try await getTransaction(id: id), transaction.categoryId == expected {
                    transaction.categoryId = replacement
                    try await updateTransaction(transaction)
                }
            }
        }
    }

    // MARK: - Private Variables

    private let subject: CurrentValueSubject<[CoreDomain.Transaction], Never>
    private let currencyByAccount: [String: String]
}

// MARK: - Private Methods

private extension DemoTransactionRepository {
    func matching(_ predicates: [TransactionPredicate]) -> [CoreDomain.Transaction] {
        subject.value
            .filter { transaction in predicates.allSatisfy { $0.matches(transaction) } }
            .sorted { $0.date > $1.date }
    }

    func currency(_ accountId: String) -> String {
        currencyByAccount[accountId] ?? ""
    }
}

/// Drafts kept in memory.
final class DemoDraftRepository: DraftRepository, @unchecked Sendable {
    // MARK: - Public Variables

    var draftsPublisher: AnyPublisher<[TransactionDraft], Never> {
        subject.eraseToAnyPublisher()
    }

    // MARK: - Constructors

    init(drafts: [TransactionDraft]) {
        subject = CurrentValueSubject(drafts)
    }

    // MARK: - Public Methods

    func getDrafts() async throws -> [TransactionDraft] {
        subject.value
    }

    func getDraft(id: String) async throws -> TransactionDraft? {
        subject.value.first { $0.id == id }
    }

    func saveDraft(_ draft: TransactionDraft) async throws {
        subject.send(subject.value.filter { $0.id != draft.id } + [draft])
    }

    func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool {
        guard subject.value.contains(where: { $0.id == draft.id && $0.needsInterpretation }) else { return false }
        try await saveDraft(draft)
        return true
    }

    func deleteDraft(id: String) async throws {
        subject.send(subject.value.filter { $0.id != id })
    }

    func deleteDrafts(recurringRuleId: String) async throws {
        subject.send(subject.value.filter { $0.recurrence?.ruleId != recurringRuleId })
    }

    func deleteAllDrafts() async throws {
        subject.send([])
    }

    // MARK: - Private Variables

    private let subject: CurrentValueSubject<[TransactionDraft], Never>
}
