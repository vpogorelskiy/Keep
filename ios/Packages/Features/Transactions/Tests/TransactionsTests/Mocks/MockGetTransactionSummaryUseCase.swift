import CoreDomain
import Foundation
import TransactionsApi

/// The store's summary computed in memory: what `transactions` matches, summed by the rules of
/// `TransactionSummary` (a legacy transfer without a received amount adds the sent one), in the
/// currencies of `accounts`. Fails with the transactions mock's error, as both read the same store.
@MainActor
final class MockGetTransactionSummaryUseCase: GetTransactionSummaryUseCase {
    /// Returned instead of the computed summary when set.
    var summaryToReturn: TransactionSummary?
    /// Every call's predicates and account, in order.
    private(set) var calls: [(predicates: [TransactionPredicate], accountId: String?)] = []

    init(
        transactions: MockGetTransactionsUseCase,
        accounts: MockGetAccountsUseCase
    ) {
        self.transactions = transactions
        self.accounts = accounts
    }

    nonisolated func execute(predicates: [TransactionPredicate], relativeTo accountId: String?) async throws -> TransactionSummary {
        try await MainActor.run {
            calls.append((predicates, accountId))
            if let error = transactions.error { throw error }
            return summaryToReturn ?? summary(of: transactions.matching(predicates), relativeTo: accountId)
        }
    }

    private let transactions: MockGetTransactionsUseCase
    private let accounts: MockGetAccountsUseCase
}

// MARK: - Private Methods

private extension MockGetTransactionSummaryUseCase {
    func summary(of matching: [Transaction], relativeTo accountId: String?) -> TransactionSummary {
        let currencies = Dictionary(accounts.accounts.map { ($0.id, $0.currencyCode) }) { first, _ in first }
        var totals: [String?: (income: Amount, expense: Amount)] = [:]
        for transaction in matching {
            switch transaction.type {
            case .income:
                totals[currencies[transaction.toAccountId], default: (.zero, .zero)].income += transaction.toAmount
            case .expense:
                totals[currencies[transaction.fromAccountId], default: (.zero, .zero)].expense += transaction.fromAmount
            case .transfer:
                guard let accountId else { continue }
                if transaction.fromAccountId == accountId {
                    totals[currencies[accountId], default: (.zero, .zero)].expense += transaction.fromAmount
                } else if transaction.toAccountId == accountId {
                    let received = transaction.toAmount == .zero ? transaction.fromAmount : transaction.toAmount
                    totals[currencies[accountId], default: (.zero, .zero)].income += received
                }
            }
        }
        let sorted = totals.sorted { ($0.key ?? "") < ($1.key ?? "") }
        return TransactionSummary(count: matching.count, totals: sorted.map {
            TransactionSummary.CurrencyTotals(currencyCode: $0.key, income: $0.value.income, expense: $0.value.expense)
        })
    }
}
