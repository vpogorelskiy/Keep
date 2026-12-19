import CoreDomain
import Foundation

/// Sums transactions in the store.
public protocol GetTransactionSummaryUseCase {
    /// Returns the count and per-currency income and expense of everything `predicates` match
    /// (see ``TransactionSummary``).
    ///
    /// Transfers add to the totals only when seen from `accountId`.
    func execute(predicates: [TransactionPredicate], relativeTo accountId: String?) async throws -> TransactionSummary
}

/// Sums transactions per category in the store.
public protocol GetCategoryTotalsUseCase {
    /// Returns the income and expense of everything `predicates` match, per category and account
    /// (see ``CategoryTotals``).
    func execute(predicates: [TransactionPredicate]) async throws -> [CategoryTotals]
}

/// Computes account balances in the store.
public protocol GetAccountBalancesUseCase {
    /// Returns each account's transactions balance at `date` (see ``TransactionRepository/getAccountBalances(asOf:)``).
    ///
    /// Add `Account.initialBalance` to get the account's balance.
    func execute(asOf date: Date) async throws -> [String: Amount]
}

/// Finds the date range of transactions in the store.
public protocol GetTransactionDateBoundsUseCase {
    /// Returns the dates of the earliest and the latest transaction `predicates` match, or `nil` when
    /// they match none.
    ///
    /// The All time period runs from the first of them to the later of the last and today.
    func execute(predicates: [TransactionPredicate]) async throws -> DateInterval?
}
