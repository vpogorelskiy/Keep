import Analytics
import CoreDomain
import GRDB
@testable import SQLiteStore
import TestSupport
import XCTest

/// Repository streams follow writes made by other repositories (what `ModelContext.didSave` did), observed
/// pages and summaries follow every transaction change, and every stream ends with its reader.
@MainActor
final class StoreObservationTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try LocalStore.inMemory()
        storage = MockSyncableStorage()
        analytics = RecordingAnalyticsService()
        accounts = AccountRepositorySQLiteImpl(store: store, automergeStorage: storage, analytics: NoOpAnalyticsService())
        transactions = TransactionRepositorySQLiteImpl(store: store, automergeStorage: storage, analytics: analytics)
    }

    // MARK: - Tests

    func testAccountBalancesFollowATransactionWrite() async throws {
        let latest = StreamRecorder(accounts.accountsUpdates())
        defer { latest.stop() }
        try await accounts.createAccount(QueryFixture.accounts[0])
        await waitUntil { latest.values.last?.first?.transactionsBalance == .zero }

        try await transactions.createTransaction(QueryFixture.make(id: "t1", amount: 12, from: "a0"))

        await waitUntil { latest.values.last?.first?.transactionsBalance == Amount(-12) }
    }

    func testOwnWritesAreInTheStreamBeforeTheWriteReturns() async throws {
        var updates = transactions.transactionsUpdates().makeAsyncIterator()

        try await transactions.createTransaction(QueryFixture.make(id: "t1"))

        // Only the newest unread value is kept, so the one waiting is the list after the write.
        let latest = await updates.next()
        XCTAssertEqual(latest?.map(\.id), ["t1"])
    }

    func testObservedPageAndSummaryFollowChanges() async throws {
        try await accounts.createAccount(QueryFixture.accounts[0])
        let query = TransactionQuery(predicates: [.isDraft(false)], limit: 2)
        let page = StreamRecorder(transactions.pageUpdates(query))
        let summary = StreamRecorder(transactions.summaryUpdates(predicates: query.predicates, relativeTo: nil))
        defer {
            page.stop()
            summary.stop()
        }
        await waitUntil { !page.values.isEmpty && !summary.values.isEmpty }

        try await transactions.createTransaction(QueryFixture.make(id: "t1", amount: 5, from: "a0", date: QueryFixture.base))
        try await transactions.createTransaction(QueryFixture.make(id: "t2", amount: 7, from: "a0", date: QueryFixture.base.addingTimeInterval(-60)))
        try await transactions.createTransaction(QueryFixture.make(id: "t3", amount: 9, from: "a0", date: QueryFixture.base.addingTimeInterval(-120)))

        await waitUntil { page.values.last?.transactions.map(\.id) == ["t1", "t2"] && summary.values.last?.count == 3 }
        XCTAssertEqual(page.values.last?.next, TransactionCursor(date: QueryFixture.base.addingTimeInterval(-60), id: "t2"))
        XCTAssertEqual(summary.values.last?.totals, [.init(currencyCode: "EUR", income: .zero, expense: Amount(21))])
    }

    func testRepositoryStream_EndsWhenTheReaderIsCancelled() async throws {
        let latest = StreamRecorder(accounts.accountsUpdates())
        await waitUntil { !latest.values.isEmpty }

        latest.stop()

        await waitUntil { latest.hasFinished }
        let count = latest.values.count
        try await accounts.createAccount(QueryFixture.accounts[0])
        XCTAssertEqual(latest.values.count, count)
    }

    func testObservedQuery_DropsACancelledReader() async throws {
        let query = ObservedQuery(store: store, initial: 0, tables: [TransactionRecord.databaseTableName]) { db in
            try TransactionRecord.fetchCount(db)
        }
        let reader = StreamRecorder(query.updates())
        await waitUntil { query.readerCount == 1 }

        reader.stop()

        await waitUntil { reader.hasFinished && query.readerCount == 0 }
    }

    func testPageUpdates_EndWhenTheReaderIsCancelled_AndTrackNothing() async throws {
        let page = StreamRecorder(transactions.pageUpdates(TransactionQuery(predicates: [], limit: 1)))
        await waitUntil { !page.values.isEmpty }

        page.stop()

        await waitUntil { page.hasFinished }
        XCTAssertEqual(analytics.events, [])
    }

    func testObservationFailure_EndsTheStream_AndIsTracked() async throws {
        let failing: AsyncStream<Int> = transactions.observe { _ in throw ObservationFailure() }

        let values = StreamRecorder(failing)

        await waitUntil { values.hasFinished }
        XCTAssertEqual(values.values, [])
        XCTAssertEqual(analytics.events, [
            .errorOccurred(layer: .localStore, errorType: "ObservationFailure", entityType: .transaction, operation: .read)
        ])
    }

    func testObservationCancelled_EndsTheStream_AndTracksNothing() async throws {
        let cancelled: AsyncStream<Int> = transactions.observe { _ in throw CancellationError() }

        let values = StreamRecorder(cancelled)

        await waitUntil { values.hasFinished }
        XCTAssertEqual(values.values, [])
        XCTAssertEqual(analytics.events, [])
    }

    // MARK: - Private Variables

    private var store: LocalStore!
    private var storage: MockSyncableStorage!
    private var analytics: RecordingAnalyticsService!
    private var accounts: AccountRepositorySQLiteImpl!
    private var transactions: TransactionRepositorySQLiteImpl!
}

private struct ObservationFailure: Error {}
