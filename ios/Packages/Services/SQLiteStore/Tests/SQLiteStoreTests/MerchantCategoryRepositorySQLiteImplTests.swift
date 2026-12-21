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
final class MerchantCategoryRepositorySQLiteImplTests: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        store = try LocalStore.inMemory()
        storage = MockSyncableStorage()
        analytics = RecordingAnalyticsService()
        sut = MerchantCategoryRepositorySQLiteImpl(store: store, automergeStorage: storage, analytics: analytics)
    }

    func testSave_NewMapping_StoresItRestoresTheTombstoneThenWritesTheDocument() async throws {
        let lidl = try mapping("Lidl", category: "groceries")

        try await sut.saveMerchantCategory(lidl)

        let stored = try await sut.getMerchantCategories()
        XCTAssertEqual(stored, [lidl])
        XCTAssertEqual(storage.restoredIds["MerchantCategory"], [lidl.id])
        XCTAssertEqual(storage.restoreCallLog, ["restoreDeleted", "save"], "the tombstone goes first")
        XCTAssertEqual(storage.savedIds, [lidl.id])
        XCTAssertEqual(analytics.events, [.entityCreated(.merchantCategory)])
    }

    func testSave_ExistingMapping_ReplacesIt() async throws {
        try await sut.saveMerchantCategory(try mapping("Lidl", category: "groceries"))
        let changed = try mapping("LIDL", category: "food")

        try await sut.saveMerchantCategory(changed)

        let stored = try await sut.getMerchantCategories()
        XCTAssertEqual(stored, [changed], "the same merchant key: one mapping, with the last spelling")
        XCTAssertEqual(analytics.events, [.entityCreated(.merchantCategory), .entityUpdated(.merchantCategory)])
    }

    func testGetByMerchant_FindsTheMappingWhateverTheSpacingAndCase() async throws {
        let petZone = try mapping("Pet Zone Sm", category: "pets")
        try await sut.saveMerchantCategory(petZone)

        let found = try await sut.getMerchantCategory(merchant: "  PET  zone sm ")
        let missing = try await sut.getMerchantCategory(merchant: "Lidl")
        let empty = try await sut.getMerchantCategory(merchant: "  ")

        XCTAssertEqual(found, petZone)
        XCTAssertNil(missing)
        XCTAssertNil(empty)
    }

    func testGetAll_SortsByMerchantAsPeopleRead() async throws {
        for (merchant, category) in [("lidl", "groceries"), ("Benu Apoteka", "pharmacy"), ("Mp459 Mm Sremska Mitrovic", "groceries")] {
            try await sut.saveMerchantCategory(try mapping(merchant, category: category))
        }

        let merchants = try await sut.getMerchantCategories().map(\.merchant)

        XCTAssertEqual(merchants, ["Benu Apoteka", "lidl", "Mp459 Mm Sremska Mitrovic"])
    }

    func testDelete_RemovesFromStoreAndDocument() async throws {
        let lidl = try mapping("Lidl", category: "groceries")
        try await sut.saveMerchantCategory(lidl)

        try await sut.deleteMerchantCategory(id: lidl.id)

        let stored = try await sut.getMerchantCategories()
        XCTAssertEqual(stored, [])
        XCTAssertEqual(storage.deletedIds, [lidl.id])
        XCTAssertEqual(analytics.events.last, .entityDeleted(.merchantCategory))
    }

    func testDelete_UnknownId_WritesNothing() async throws {
        try await sut.deleteMerchantCategory(id: "missing")

        XCTAssertEqual(storage.deleteBatchCallCount, 0)
        XCTAssertEqual(analytics.events, [])
    }

    /// The relearn path (AC #4): a deleted mapping's id is tombstoned, so the save restores it first.
    func testSave_AfterDelete_RestoresTheTombstoneBeforeWritingAgain() async throws {
        let lidl = try mapping("Lidl", category: "groceries")
        try await sut.saveMerchantCategory(lidl)
        try await sut.deleteMerchantCategory(id: lidl.id)

        try await sut.saveMerchantCategory(lidl)

        XCTAssertEqual(storage.restoredIds["MerchantCategory"], [lidl.id, lidl.id])
        XCTAssertEqual(storage.restoreCallLog.suffix(2), ["restoreDeleted", "save"])
        let stored = try await sut.getMerchantCategories()
        XCTAssertEqual(stored, [lidl])
    }

    func testPublisher_AlreadyHoldsTheMappingWhenTheWriteReturns() async throws {
        var latest: [MerchantCategory] = []
        let subscription = sut.merchantCategoriesPublisher.sink { latest = $0 }
        defer { subscription.cancel() }
        let lidl = try mapping("Lidl", category: "groceries")

        try await sut.saveMerchantCategory(lidl)
        XCTAssertEqual(latest, [lidl])

        try await sut.deleteMerchantCategory(id: lidl.id)
        XCTAssertEqual(latest, [])
    }

    func testDocumentWriteFails_ErrorReachesTheCaller() async throws {
        storage.shouldThrowOnSave = NSError(domain: "document", code: 1)

        do {
            try await sut.saveMerchantCategory(try mapping("Lidl", category: "groceries"))
            XCTFail("expected the document write to fail")
        } catch {
            XCTAssertEqual((error as NSError).domain, "document")
        }
        XCTAssertEqual(analytics.events, [])
    }

    func testRefusedWrite_ReachesNeitherTheStoreNorTheDocument() async throws {
        sut = MerchantCategoryRepositorySQLiteImpl(
            store: store,
            automergeStorage: storage,
            analytics: analytics,
            writeGate: SyncWriteGate(access: .refusing(.unavailable(.missing)))
        )

        do {
            try await sut.saveMerchantCategory(try mapping("Lidl", category: "groceries"))
            XCTFail("expected the write to be refused")
        } catch let error as DocumentUnavailableError {
            XCTAssertEqual(error.availability, .unavailable(.missing))
        }

        let stored = try await sut.getMerchantCategories()
        XCTAssertEqual(stored, [])
        XCTAssertEqual(storage.savedIds, [])
    }

    // MARK: - Private Variables

    private var store: LocalStore!
    private var storage: MockSyncableStorage!
    private var analytics: RecordingAnalyticsService!
    private var sut: MerchantCategoryRepositorySQLiteImpl!

}

// MARK: - Private Methods

private extension MerchantCategoryRepositorySQLiteImplTests {
    func mapping(
        _ merchant: String,
        category: String
    ) throws -> MerchantCategory {
        try XCTUnwrap(MerchantCategory(merchant: merchant, categoryId: category))
    }
}
