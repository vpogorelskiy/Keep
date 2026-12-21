import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation
@testable import SQLiteStore
import TestSupport
import XCTest

@MainActor
final class CategoryRepositorySQLiteImplTests: XCTestCase {
    private var sut: CategoryRepositorySQLiteImpl!
    private var storage: MockSyncableStorage!
    private var analytics: RecordingAnalyticsService!

    override func setUp() async throws {
        storage = MockSyncableStorage()
        analytics = RecordingAnalyticsService()
        sut = CategoryRepositorySQLiteImpl(
            store: try LocalStore.inMemory(),
            automergeStorage: storage,
            analytics: analytics
        )
    }

    func testCreate_roundTripsAndWritesTheDocument() async throws {
        let category = SpendingCategory(id: "c1", name: "Food", icon: "fork", type: .expense)

        try await sut.createCategory(category)

        let stored = try await sut.getCategory(id: "c1")
        XCTAssertEqual(stored, category)
        XCTAssertEqual(storage.savedIds, ["c1"])
        XCTAssertEqual(analytics.events, [.entityCreated(.category)])
    }

    func testGetCategory_missing_isNil() async throws {
        let missing = try await sut.getCategory(id: "nope")
        XCTAssertNil(missing)
    }

    func testPublisher_alreadyHoldsTheValueWhenTheWriteReturns() async throws {
        var latest: [SpendingCategory] = []
        let subscription = sut.categoriesPublisher.sink { latest = $0 }
        defer { subscription.cancel() }

        try await sut.createCategory(SpendingCategory(id: "c1", name: "Food"))
        XCTAssertEqual(latest.map(\.id), ["c1"])

        try await sut.updateCategory(SpendingCategory(id: "c1", name: "Groceries"))
        XCTAssertEqual(latest.map(\.name), ["Groceries"])

        try await sut.deleteCategory(id: "c1")
        XCTAssertTrue(latest.isEmpty)
    }

    func testUpdate_replacesTheRowAndWritesTheDocument() async throws {
        try await sut.createCategory(SpendingCategory(id: "c1", name: "Food"))

        try await sut.updateCategory(SpendingCategory(id: "c1", name: "Groceries", icon: "cart"))

        let all = try await sut.getCategories()
        XCTAssertEqual(all.count, 1)
        XCTAssertEqual(all.first?.name, "Groceries")
        XCTAssertEqual(all.first?.icon, "cart")
        XCTAssertEqual(storage.savedIds, ["c1", "c1"])
        XCTAssertEqual(analytics.events, [.entityCreated(.category), .entityUpdated(.category)])
    }

    func testCreate_existingId_replacesTheRow() async throws {
        try await sut.createCategory(SpendingCategory(id: "c1", name: "Food"))

        try await sut.createCategory(SpendingCategory(id: "c1", name: "Other"))

        let all = try await sut.getCategories()
        XCTAssertEqual(all.map(\.name), ["Other"])
    }

    func testCreateCategories_savesOneBatchInOrder() async throws {
        try await sut.createCategories([
            SpendingCategory(id: "b", name: "B"),
            SpendingCategory(id: "a", name: "A")
        ])

        let ids = try await sut.getCategories().map(\.id)
        XCTAssertEqual(ids, ["b", "a"], "in the order they were added")
        XCTAssertEqual(storage.savedIds, ["b", "a"])
        XCTAssertEqual(storage.restoreCallLog, ["saveBatch"])
        XCTAssertTrue(analytics.events.isEmpty)
    }

    func testCreateCategories_empty_touchesNothing() async throws {
        try await sut.createCategories([])

        XCTAssertTrue(storage.savedIds.isEmpty)
        XCTAssertTrue(storage.restoreCallLog.isEmpty)
    }

    func testDelete_removesTheRowAndTheDocumentEntry() async throws {
        try await sut.createCategory(SpendingCategory(id: "c1", name: "Food"))

        try await sut.deleteCategory(id: "c1")

        let remaining = try await sut.getCategories()
        XCTAssertTrue(remaining.isEmpty)
        XCTAssertEqual(storage.deletedIds, ["c1"])
        XCTAssertEqual(analytics.events.last, .entityDeleted(.category))
    }

    func testDeleteCategories_removesAllInOneBatchAndTracksEach() async throws {
        try await sut.createCategories([
            SpendingCategory(id: "a", name: "A"),
            SpendingCategory(id: "b", name: "B"),
            SpendingCategory(id: "c", name: "C")
        ])

        try await sut.deleteCategories(ids: ["a", "c"])

        let ids = try await sut.getCategories().map(\.id)
        XCTAssertEqual(ids, ["b"])
        XCTAssertEqual(storage.deletedIds, ["a", "c"])
        XCTAssertEqual(storage.deleteBatchCallCount, 1)
        XCTAssertEqual(analytics.events, [.entityDeleted(.category), .entityDeleted(.category)])
    }

    func testDeleteCategories_empty_touchesNothing() async throws {
        try await sut.deleteCategories(ids: [])

        XCTAssertEqual(storage.deleteBatchCallCount, 0)
        XCTAssertTrue(analytics.events.isEmpty)
    }

    func testTopLevelAndSubcategories() async throws {
        try await sut.createCategories([
            SpendingCategory(id: "root", name: "Housing"),
            SpendingCategory(id: "child", name: "Rent", parentCategoryId: "root"),
            SpendingCategory(id: "other", name: "Food")
        ])

        let topLevel = try await sut.getTopLevelCategories().map(\.id)
        let children = try await sut.getSubcategories(parentId: "root").map(\.id)

        XCTAssertEqual(topLevel, ["root", "other"])
        XCTAssertEqual(children, ["child"])
    }

    func testGetCategories_alsoPublishes() async throws {
        try await sut.createCategory(SpendingCategory(id: "c1", name: "Food"))
        var latest: [SpendingCategory] = []
        let subscription = sut.categoriesPublisher.sink { latest = $0 }
        defer { subscription.cancel() }

        _ = try await sut.getCategories()

        await waitUntil { latest.map(\.id) == ["c1"] }
    }

    func testFailedDocumentWrite_keepsTheStoreWrite_andThrows() async throws {
        storage.shouldThrowOnSave = NSError(domain: "document", code: 1)

        do {
            try await sut.createCategory(SpendingCategory(id: "c1", name: "Food"))
            XCTFail("Expected the document write to fail")
        } catch {}

        let local = try await sut.getCategories().map(\.id)
        XCTAssertEqual(local, ["c1"])
        XCTAssertTrue(analytics.events.isEmpty)
    }

    func testRefusedWrite_touchesNothing() async throws {
        let gate = SyncWriteGate(access: .refusing(.closed))
        let repository = CategoryRepositorySQLiteImpl(
            store: try LocalStore.inMemory(),
            automergeStorage: storage,
            analytics: analytics,
            writeGate: gate
        )

        do {
            try await repository.createCategory(SpendingCategory(id: "c1", name: "Food"))
            XCTFail("Expected the write to be refused")
        } catch {}

        let local = try await repository.getCategories()
        XCTAssertTrue(local.isEmpty)
        XCTAssertTrue(storage.savedIds.isEmpty)
    }
}
