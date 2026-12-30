import Analytics
import CoreDomain
@testable import SQLiteStore
import XCTest

@MainActor
final class CategoryRestoreTests: XCTestCase {
    func testRestoreClearsSyncTombstonesAndRecreatesOriginalIds() async throws {
        let store = try LocalStore.inMemory()
        let storage = MockSyncableStorage()
        let repository = CategoryRepositorySQLiteImpl(
            store: store,
            automergeStorage: storage,
            analytics: NoOpAnalyticsService()
        )
        let values = [SpendingCategory(id: "root", name: "Housing"),
                      SpendingCategory(id: "child", name: "Rent", parentCategoryId: "root")]
        try await repository.restoreCategories(values)
        XCTAssertEqual(storage.restoredIds["SpendingCategory"], ["root", "child"])
        XCTAssertEqual(storage.savedIds, ["root", "child"])
        let restored = try await repository.getCategories()
        XCTAssertEqual(Set(restored.map(\.id)), ["root", "child"])
        XCTAssertEqual(restored.first { $0.id == "child" }?.parentCategoryId, "root")
        XCTAssertEqual(storage.restoreCallLog, ["restoreDeleted", "saveBatch"])
    }

    func testRestoreWritesTheStoreBeforeTheDocument() async throws {
        let store = try LocalStore.inMemory()
        let storage = MockSyncableStorage()
        storage.shouldThrowOnSave = NSError(domain: "document", code: 1)
        let repository = CategoryRepositorySQLiteImpl(
            store: store,
            automergeStorage: storage,
            analytics: NoOpAnalyticsService()
        )
        do {
            try await repository.restoreCategories([SpendingCategory(id: "root", name: "Housing")])
            XCTFail("Expected the document write to fail")
        } catch {}
        let local = try await repository.getCategories()
        XCTAssertEqual(local.map(\.id), ["root"])
    }
}
