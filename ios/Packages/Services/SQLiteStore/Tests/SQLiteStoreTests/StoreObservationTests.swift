import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import GRDB
@testable import SQLiteStore
import TestSupport
import XCTest

/// Publishers follow writes made by other repositories (what `ModelContext.didSave` did), and
/// observed pages and summaries follow every transaction change.
@MainActor
final class StoreObservationTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        store = try LocalStore.inMemory()
        storage = MockSyncableStorage()
        accounts = AccountRepositorySQLiteImpl(store: store, automergeStorage: storage, analytics: NoOpAnalyticsService())
        transactions = TransactionRepositorySQLiteImpl(store: store, automergeStorage: storage, analytics: NoOpAnalyticsService())
    }

    override func tearDown() async throws {
        cancellables.removeAll()
        try await super.tearDown()
    }

    // MARK: - Tests

    func testAccountBalancesRepublishWhenATransactionIsWritten() async throws {
        var latest: [Account] = []
        accounts.accountsPublisher.sink { latest = $0 }.store(in: &cancellables)
        try await accounts.createAccount(QueryFixture.accounts[0])
        XCTAssertEqual(latest.first?.transactionsBalance, .zero)

        try await transactions.createTransaction(QueryFixture.make(id: "t1", amount: 12, from: "a0"))

        await waitUntil { latest.first?.transactionsBalance == Amount(-12) }
    }

    func testOwnWritesArePublishedBeforeTheWriteReturns() async throws {
        var latest: [Transaction] = []
        transactions.transactionsPublisher.sink { latest = $0 }.store(in: &cancellables)

        try await transactions.createTransaction(QueryFixture.make(id: "t1"))

        XCTAssertEqual(latest.map(\.id), ["t1"])
    }

    func testObservedPageAndSummaryFollowChanges() async throws {
        try await accounts.createAccount(QueryFixture.accounts[0])
        var page: TransactionPage?
        var summary: TransactionSummary?
        let query = TransactionQuery(predicates: [.isDraft(false)], limit: 2)
        transactions.observePage(query).sink { page = $0 }.store(in: &cancellables)
        transactions.observeSummary(predicates: query.predicates, relativeTo: nil).sink { summary = $0 }.store(in: &cancellables)
        await waitUntil { page != nil && summary != nil }

        try await transactions.createTransaction(QueryFixture.make(id: "t1", amount: 5, from: "a0", date: QueryFixture.base))
        try await transactions.createTransaction(QueryFixture.make(id: "t2", amount: 7, from: "a0", date: QueryFixture.base.addingTimeInterval(-60)))
        try await transactions.createTransaction(QueryFixture.make(id: "t3", amount: 9, from: "a0", date: QueryFixture.base.addingTimeInterval(-120)))

        await waitUntil { page?.transactions.map(\.id) == ["t1", "t2"] && summary?.count == 3 }
        XCTAssertEqual(page?.next, TransactionCursor(date: QueryFixture.base.addingTimeInterval(-60), id: "t2"))
        XCTAssertEqual(summary?.totals, [.init(currencyCode: "EUR", income: .zero, expense: Amount(21))])
    }

    // MARK: - Private Variables

    private var store: LocalStore!
    private var storage: MockSyncableStorage!
    private var accounts: AccountRepositorySQLiteImpl!
    private var transactions: TransactionRepositorySQLiteImpl!
    private var cancellables = Set<AnyCancellable>()
}
