import Analytics
import CoreDomain
import GRDB
@testable import SQLiteStore
import XCTest

/// Summary totals, category totals, account balances and name matching in keyword search. The
/// aggregates are also checked against `TransactionRepository`'s in-memory defaults, which test doubles use.
final class TransactionAggregateTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try LocalStore.inMemory()
        try QueryFixture.insertReferenceData(into: store)
    }

    // MARK: - Summary

    func testSummaryMatchesTheListTotalsRules() throws {
        try QueryFixture.insert(QueryFixture.transactions, into: store)
        let predicateSets: [[TransactionPredicate]] = [
            [],
            [.accountId("a0")],
            [.accountId("a3")],
            [.text("cafe")]
        ]
        for predicates in predicateSets {
            let accountId = predicates.compactMap { predicate -> String? in
                if case .accountId(let id) = predicate { return id }
                return nil
            }.first
            let summary = try store.writer.read { db in
                try TransactionQueries.summary(predicates, relativeTo: accountId, in: db)
            }
            XCTAssertEqual(summary, expectedSummary(predicates, relativeTo: accountId), "\(predicates)")
        }
    }

    func testSummaryCountsTransfersOnlyFromAnAccountsPointOfView() throws {
        try QueryFixture.insert([
            QueryFixture.make(id: "out", type: .transfer, amount: 30, received: 30, from: "a0", to: "a1"),
            QueryFixture.make(id: "in", type: .transfer, amount: 40, received: 44, from: "a2", to: "a0"),
            QueryFixture.make(id: "legacy", type: .transfer, amount: 5, received: 0, from: "a1", to: "a0")
        ], into: store)

        let all = try store.writer.read { db in try TransactionQueries.summary([], relativeTo: nil, in: db) }
        let fromA0 = try store.writer.read { db in try TransactionQueries.summary([.accountId("a0")], relativeTo: "a0", in: db) }

        XCTAssertEqual(all, TransactionSummary(count: 3, totals: []))
        XCTAssertEqual(fromA0, TransactionSummary(count: 3, totals: [
            .init(currencyCode: "EUR", income: Amount(49), expense: Amount(30))
        ]))
    }

    // MARK: - Balances

    func testBalancesFollowTheIncrementalRules() throws {
        try QueryFixture.insert(QueryFixture.transactions, into: store)

        let balances = try store.writer.read { db in try TransactionQueries.balances(in: db) }

        XCTAssertEqual(balances, expectedBalances(QueryFixture.transactions))
    }

    func testBalancesSkipDraftsCountSplitPartsAndUseTheReceivedAmount() throws {
        try QueryFixture.insert([
            QueryFixture.make(id: "expense", amount: 10, from: "a0"),
            QueryFixture.make(id: "draft", amount: 1_000, from: "a0", isDraft: true),
            QueryFixture.make(id: "split-1", amount: 10, from: "a0", groupId: "split"),
            QueryFixture.make(id: "split-2", amount: 20, from: "a0", groupId: "split"),
            QueryFixture.make(id: "income", type: .income, amount: 7, to: "a2"),
            QueryFixture.make(id: "fx", type: .transfer, amount: 100, received: 117, from: "a0", to: "a2"),
            QueryFixture.make(id: "legacy", type: .transfer, amount: 5, received: 0, from: "a1", to: "a0")
        ], into: store)

        let balances = try store.writer.read { db in try TransactionQueries.balances(in: db) }

        XCTAssertEqual(balances, ["a0": Amount(-10 - 30 - 100 + 5), "a1": Amount(-5), "a2": Amount(7 + 117)])
    }

    func testBalancesAsOfADateIgnoreLaterTransactions() throws {
        try QueryFixture.insert([
            QueryFixture.make(id: "old", amount: 10, from: "a0", date: QueryFixture.base.addingTimeInterval(-86_400)),
            QueryFixture.make(id: "new", amount: 20, from: "a0", date: QueryFixture.base)
        ], into: store)

        let balances = try store.writer.read { db in
            try TransactionQueries.balances(asOf: QueryFixture.base.addingTimeInterval(-1), in: db)
        }

        XCTAssertEqual(balances, ["a0": Amount(-10)])
    }

    // MARK: - Category totals

    func testCategoryTotalsMatchTheInMemoryDefaults() async throws {
        try QueryFixture.insert(QueryFixture.transactions, into: store)
        let predicateSets: [[TransactionPredicate]] = [
            [],
            [.isDraft(false)],
            [.transactionType(.expense)],
            [.transactionType(.income)],
            [
                .dateInRange(from: QueryFixture.base.addingTimeInterval(-5 * 86_400), to: QueryFixture.base),
                .transactionTypes([.income, .expense])
            ],
            [.accountId("a3"), .isDraft(false)],
            [.categoryIdIn(["c1", "c2"]), .groupId("t011-group")]
        ]
        for predicates in predicateSets {
            let stored = try await sqlRepository().getCategoryTotals(predicates: predicates)
            let expected = try await InMemoryTransactionRepository(QueryFixture.transactions).getCategoryTotals(predicates: predicates)
            XCTAssertFalse(expected.isEmpty, "\(predicates)")
            XCTAssertEqual(stored, expected, "\(predicates)")
        }
    }

    func testCategoryTotalsSumPerCategoryAndAccountAndSkipTransfers() async throws {
        let transactions = [
            QueryFixture.make(id: "food-1", amount: 10, from: "a0", categoryId: "food"),
            QueryFixture.make(id: "food-2", amount: 5, from: "a0", categoryId: "food"),
            QueryFixture.make(id: "food-usd", amount: 7, from: "a2", categoryId: "food"),
            QueryFixture.make(id: "salary", type: .income, amount: 100, to: "a0", categoryId: "salary"),
            QueryFixture.make(id: "loose", amount: 3, from: "a1"),
            QueryFixture.make(id: "move", type: .transfer, amount: 50, from: "a0", to: "a1", categoryId: "food")
        ]
        try QueryFixture.insert(transactions, into: store)

        let stored = try await sqlRepository().getCategoryTotals(predicates: [])
        let inMemory = try await InMemoryTransactionRepository(transactions).getCategoryTotals(predicates: [])

        let expected = [
            CategoryTotals(categoryId: nil, accountId: "a1", income: .zero, expense: 3),
            CategoryTotals(categoryId: "food", accountId: "a0", income: .zero, expense: 15),
            CategoryTotals(categoryId: "food", accountId: "a2", income: .zero, expense: 7),
            CategoryTotals(categoryId: "salary", accountId: "a0", income: 100, expense: .zero)
        ]
        XCTAssertEqual(stored, expected)
        XCTAssertEqual(inMemory, expected)
    }

    // MARK: - Balances as of a date

    func testAccountBalancesAsOfADateMatchTheInMemoryDefaults() async throws {
        try QueryFixture.insert(QueryFixture.transactions, into: store)
        let dates = [
            QueryFixture.base.addingTimeInterval(-30 * 86_400),
            QueryFixture.base.addingTimeInterval(-7 * 3_600),
            QueryFixture.base.addingTimeInterval(-1),
            QueryFixture.base,
            Date.distantFuture
        ]
        for date in dates {
            let stored = try await sqlRepository().getAccountBalances(asOf: date)
            let expected = try await InMemoryTransactionRepository(QueryFixture.transactions).getAccountBalances(asOf: date)
            XCTAssertEqual(stored, expected, "\(date)")
        }
        let all = try await sqlRepository().getAccountBalances(asOf: .distantFuture)
        XCTAssertEqual(all, expectedBalances(QueryFixture.transactions), "every transaction counts by the account balance rules")
    }

    // MARK: - Keyword search on names

    func testKeywordSearchAlsoMatchesAccountAndCategoryNames() throws {
        try QueryFixture.insert(QueryFixture.transactions, into: store)

        let byAccount = try ids(for: [.text("CAROB")])
        let byCategory = try ids(for: [.text("grocer")])

        let expectedByAccount = QueryFixture.transactions.filter {
            $0.fromAccountId == "a1" || $0.toAccountId == "a1" || TransactionSearchText.make(for: $0).contains("carob")
        }
        let expectedByCategory = QueryFixture.transactions.filter {
            $0.categoryId == "c3" || TransactionSearchText.make(for: $0).contains("grocer")
        }
        XCTAssertFalse(expectedByAccount.isEmpty)
        XCTAssertFalse(expectedByCategory.isEmpty)
        XCTAssertEqual(byAccount, QueryFixture.sorted(expectedByAccount).map(\.id))
        XCTAssertEqual(byCategory, QueryFixture.sorted(expectedByCategory).map(\.id))
    }

    // MARK: - Private Variables

    private var store: LocalStore!
}

// MARK: - Private Methods

private extension TransactionAggregateTests {
    func sqlRepository() -> TransactionRepositorySQLiteImpl {
        TransactionRepositorySQLiteImpl(store: store, automergeStorage: MockSyncableStorage(), analytics: NoOpAnalyticsService())
    }

    func ids(for predicates: [TransactionPredicate]) throws -> [String] {
        try store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(predicates: predicates), in: db).transactions.map(\.id)
        }
    }

    /// The Transactions list's rules (`TransactionsViewModel.calculateTransactionAmount`), with a
    /// legacy transfer's missing received amount read as the sent amount.
    func expectedSummary(_ predicates: [TransactionPredicate], relativeTo accountId: String?) -> TransactionSummary {
        let accountCurrencies = Dictionary(uniqueKeysWithValues: QueryFixture.accounts.map { ($0.id, $0.currencyCode) })
        let matching = QueryFixture.transactions.filter { transaction in
            predicates.allSatisfy { predicate in
                if case .text(let query) = predicate {
                    let term = TransactionSearchText.term(query)
                    let names = [transaction.fromAccountId, transaction.toAccountId].compactMap { id in QueryFixture.accounts.first { $0.id == id }?.name }
                        + QueryFixture.categories.filter { $0.id == transaction.categoryId }.map(\.name)
                    return predicate.matches(transaction) || names.contains { TransactionSearchText.fold($0).contains(term) }
                }
                return predicate.matches(transaction)
            }
        }
        var totals: [String?: (income: Amount, expense: Amount)] = [:]
        for transaction in matching {
            switch transaction.type {
            case .income:
                totals[accountCurrencies[transaction.toAccountId], default: (.zero, .zero)].income += transaction.toAmount
            case .expense:
                totals[accountCurrencies[transaction.fromAccountId], default: (.zero, .zero)].expense += transaction.fromAmount
            case .transfer:
                guard let accountId else { continue }
                if transaction.fromAccountId == accountId {
                    totals[accountCurrencies[accountId], default: (.zero, .zero)].expense += transaction.fromAmount
                } else if transaction.toAccountId == accountId {
                    let received = transaction.toAmount == .zero ? transaction.fromAmount : transaction.toAmount
                    totals[accountCurrencies[accountId], default: (.zero, .zero)].income += received
                }
            }
        }
        let sorted = totals.sorted { ($0.key ?? "") < ($1.key ?? "") }
        return TransactionSummary(count: matching.count, totals: sorted.map {
            TransactionSummary.CurrencyTotals(currencyCode: $0.key, income: $0.value.income, expense: $0.value.expense)
        })
    }

    /// The balance rules of the removed `AccountBalanceSyncService`, applied one transaction at a time.
    func expectedBalances(_ transactions: [Transaction]) -> [String: Amount] {
        var balances: [String: Amount] = [:]
        for transaction in transactions where !transaction.isDraft {
            switch transaction.type {
            case .expense:
                balances[transaction.fromAccountId, default: .zero] -= transaction.fromAmount
            case .income:
                balances[transaction.toAccountId, default: .zero] += transaction.toAmount
            case .transfer:
                balances[transaction.fromAccountId, default: .zero] -= transaction.fromAmount
                balances[transaction.toAccountId, default: .zero] += transaction.toAmount != .zero ? transaction.toAmount : transaction.fromAmount
            }
        }
        return balances
    }
}
