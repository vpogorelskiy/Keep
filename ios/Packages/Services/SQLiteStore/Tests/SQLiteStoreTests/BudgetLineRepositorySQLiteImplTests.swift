import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation
@testable import SQLiteStore
import StorageApi
import XCTest

@MainActor
final class BudgetLineRepositorySQLiteImplTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        store = try LocalStore.inMemory()
        storage = MockSyncableStorage()
        analytics = RecordingAnalyticsService()
        sut = BudgetLineRepositorySQLiteImpl(store: store, automergeStorage: storage, analytics: analytics)
    }

    func testSave_FirstPlan_StoresLinesRestoresTombstonesThenWritesTheDocument() async throws {
        let lines = [Constants.income, Constants.food]

        try await sut.saveBudgetLines(lines, deletingIds: [])

        let stored = try await sut.getBudgetLines()
        XCTAssertEqual(stored, [Constants.food, Constants.income], "ordered by id")
        XCTAssertEqual(storage.restoredIds["BudgetLine"], [BudgetLine.incomeId, "food"])
        XCTAssertEqual(storage.restoreCallLog, ["restoreDeleted", "saveBatch"], "tombstones go first")
        XCTAssertEqual(storage.savedIds, [BudgetLine.incomeId, "food"])
        XCTAssertEqual(storage.deleteBatchCallCount, 0)
        XCTAssertEqual(analytics.events, [.entityCreated(.budgetLine)])
    }

    func testSave_EditOfAPlan_UpsertsAndDeletesInOneCall() async throws {
        try await sut.saveBudgetLines([Constants.income, Constants.food], deletingIds: [])
        var editedIncome = Constants.income
        editedIncome.amount = 4_500

        try await sut.saveBudgetLines([editedIncome, Constants.other], deletingIds: ["food"])

        let stored = try await sut.getBudgetLines()
        XCTAssertEqual(stored, [editedIncome, Constants.other])
        XCTAssertEqual(storage.deletedIds, ["food"])
        XCTAssertEqual(storage.deleteBatchCallCount, 1)
        XCTAssertEqual(analytics.events, [.entityCreated(.budgetLine), .entityUpdated(.budgetLine)])
    }

    func testSave_LineRemovedEarlier_IsRestoredInTheDocumentBeforeItIsWritten() async throws {
        try await sut.saveBudgetLines([Constants.income, Constants.food], deletingIds: [])
        try await sut.saveBudgetLines([], deletingIds: ["food"])

        try await sut.saveBudgetLines([Constants.food], deletingIds: [])

        XCTAssertEqual(storage.restoredIds["BudgetLine"], [BudgetLine.incomeId, "food", "food"])
        XCTAssertEqual(storage.restoreCallLog.suffix(2), ["restoreDeleted", "saveBatch"])
        let stored = try await sut.getBudgetLines()
        XCTAssertEqual(stored, [Constants.food, Constants.income])
    }

    func testSave_NothingToWrite_DoesNothing() async throws {
        try await sut.saveBudgetLines([], deletingIds: [])

        XCTAssertEqual(storage.restoreCallLog, [])
        XCTAssertEqual(analytics.events, [])
    }

    func testPublisher_AlreadyHoldsTheLinesWhenTheWriteReturns() async throws {
        var latest: [BudgetLine] = []
        let subscription = sut.budgetLinesPublisher.sink { latest = $0 }
        defer { subscription.cancel() }

        try await sut.saveBudgetLines([Constants.income], deletingIds: [])
        XCTAssertEqual(latest, [Constants.income])

        try await sut.deleteAllBudgetLines()
        XCTAssertEqual(latest, [])
    }

    func testDeleteAll_DeletesEveryLineFromStoreAndDocument() async throws {
        try await sut.saveBudgetLines([Constants.income, Constants.food, Constants.other], deletingIds: [])

        try await sut.deleteAllBudgetLines()

        let stored = try await sut.getBudgetLines()
        XCTAssertEqual(stored, [])
        XCTAssertEqual(Set(storage.deletedIds), [BudgetLine.incomeId, BudgetLine.otherId, "food"])
        XCTAssertEqual(storage.deleteBatchCallCount, 1)
        XCTAssertEqual(analytics.events.last, .entityDeleted(.budgetLine))
    }

    func testDeleteAll_WithoutAPlan_WritesNothing() async throws {
        try await sut.deleteAllBudgetLines()

        XCTAssertEqual(storage.deleteBatchCallCount, 0)
        XCTAssertEqual(analytics.events, [])
    }

    func testDocumentWriteFails_ErrorReachesTheCaller() async throws {
        storage.shouldThrowOnSave = NSError(domain: "document", code: 1)

        do {
            try await sut.saveBudgetLines([Constants.income], deletingIds: [])
            XCTFail("expected the document write to fail")
        } catch {
            XCTAssertEqual((error as NSError).domain, "document")
        }
        XCTAssertEqual(analytics.events, [])
    }

    func testRefusedWrite_ReachesNeitherTheStoreNorTheDocument() async throws {
        sut = BudgetLineRepositorySQLiteImpl(
            store: store,
            automergeStorage: storage,
            analytics: analytics,
            writeGate: SyncWriteGate(access: .refusing(.unavailable(.missing)))
        )

        do {
            try await sut.saveBudgetLines([Constants.income], deletingIds: [])
            XCTFail("expected the write to be refused")
        } catch let error as DocumentUnavailableError {
            XCTAssertEqual(error.availability, .unavailable(.missing))
        }

        let stored = try await sut.getBudgetLines()
        XCTAssertEqual(stored, [])
        XCTAssertEqual(storage.savedIds, [])
    }

    // MARK: - Private Variables

    private var store: LocalStore!
    private var storage: MockSyncableStorage!
    private var analytics: RecordingAnalyticsService!
    private var sut: BudgetLineRepositorySQLiteImpl!

    // MARK: - Constants

    private enum Constants {
        static let income = BudgetLine.income(amount: 4_000, currencyCode: "USD")
        static let food = BudgetLine.category("food", amount: 500, currencyCode: "EUR")
        static let other = BudgetLine.other(amount: 300, currencyCode: "USD")
    }
}
