import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import CoreUtilities
import StorageApi
@testable import SQLiteStore
import TestSupport
import XCTest

/// Repository writes only happen with a valid document: held during an open, refused without one.
@MainActor
final class WriteAccessTests: XCTestCase {
    func testRefusedWrite_ReachesNeitherTheStoreNorTheDocument() async throws {
        let store = try LocalStore.inMemory()
        let storage = MockSyncableStorage()
        let gate = SyncWriteGate(access: .refusing(.unavailable(.missing)))
        let repository = makeCategoryRepository(store: store, storage: storage, gate: gate)

        do {
            try await repository.createCategory(SpendingCategory(id: "food", name: "Food"))
            XCTFail("expected the write to be refused")
        } catch let error as DocumentUnavailableError {
            XCTAssertEqual(error.availability, .unavailable(.missing))
        }

        let categories = try await repository.getCategories()
        XCTAssertEqual(categories, [])
        XCTAssertEqual(storage.savedIds, [])
    }

    func testHeldWrite_RunsOnceTheDocumentIsOpen() async throws {
        let store = try LocalStore.inMemory()
        let storage = MockSyncableStorage()
        let gate = SyncWriteGate(access: .holding)
        let repository = makeCategoryRepository(store: store, storage: storage, gate: gate)

        let write = Task { try await repository.createCategory(SpendingCategory(id: "food", name: "Food")) }
        // Asserting that the write did not run: give it time to.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(storage.savedIds, [])

        await gate.open()
        try await write.value

        XCTAssertEqual(storage.savedIds, ["food"])
    }

    func testAvailability_DrivesTheGate() async throws {
        let sharing = MockCloudSharing()
        let gate = SyncWriteGate(access: .holding)
        let sut = try makeHydrationService(sharing: sharing, gate: gate)
        await sut.start()

        sharing.availabilitySubject.send(.opening(isDownloading: false))
        sharing.availabilitySubject.send(.unavailable(.timedOut))
        await waitForAccess(gate, .refusing(.unavailable(.timedOut)))

        // A retry keeps refusing, and a success opens the gate.
        sharing.availabilitySubject.send(.opening(isDownloading: false))
        sharing.availabilitySubject.send(.available)
        await sut.waitUntilHydrated()
        await waitForAccess(gate, .open)
    }

    func testHydration_WhenTheDocumentCantBeRead_StillReleasesWritesAndSeeds() async throws {
        let sharing = MockCloudSharing()
        let gate = SyncWriteGate(access: .holding)
        let store = try LocalStore.inMemory()
        let storage = MockSyncableStorage()
        storage.shouldThrowOnFetchAll = NSError(domain: "document", code: 1)
        let repository = makeCategoryRepository(store: store, storage: MockSyncableStorage(), gate: gate)
        let sut = try makeHydrationService(
            sharing: sharing,
            gate: gate,
            store: store,
            categoryRepository: repository,
            storage: storage
        )

        await sut.hydrateIfNeeded()

        let access = await gate.access
        XCTAssertEqual(access, .open)
        let categories = try await repository.getCategories()
        XCTAssertFalse(categories.isEmpty, "seeding runs after writes are released")
    }

    func testFailedWrite_RechecksTheFileAndForgetsHeadsWhenTheDocumentCantBeRead() async throws {
        let sharing = MockCloudSharing()
        sharing.availabilitySubject.send(.available)
        sharing.onRecheck = { sharing.availabilitySubject.send(.unavailable(.missing)) }
        let gate = SyncWriteGate()
        let storage = MockSyncableStorage()
        storage.shouldThrowOnFetchAll = NSError(domain: "document", code: 1)
        let sut = try makeHydrationService(sharing: sharing, gate: gate, storage: storage)
        await sut.start()
        await sut.waitUntilHydrated()
        // The first fill already failed on the unreadable document and forgot the heads once.
        let forgottenAtStart = sharing.reflectedVersions.count

        _ = try? await gate.write { throw NSError(domain: "document", code: 2) }

        await waitUntil {
            sharing.recheckCount == 1
                && sharing.reflectedVersions.count == forgottenAtStart + 1
                && sharing.reflectedVersions.last == Data()
        }
        let access = await gate.access
        XCTAssertEqual(access, .refusing(.unavailable(.missing)))
    }

    func testFirstOpen_SeedingThroughTheHeldGateDoesNotDeadlock() async throws {
        let sharing = MockCloudSharing()
        let gate = SyncWriteGate(access: .holding)
        let store = try LocalStore.inMemory()
        let repository = makeCategoryRepository(store: store, storage: MockSyncableStorage(), gate: gate)
        let sut = try makeHydrationService(
            sharing: sharing,
            gate: gate,
            store: store,
            categoryRepository: repository
        )
        await sut.start()

        sharing.availabilitySubject.send(.available)
        await sut.waitUntilHydrated()

        let categories = try await repository.getCategories()
        XCTAssertFalse(categories.isEmpty)
    }

    func testWaitUntilHydratedOrUnavailable_ReturnsOnceTheDocumentIsUnavailable_AfterTheGateRefuses() async throws {
        let sharing = MockCloudSharing()
        let gate = SyncWriteGate(access: .holding)
        let sut = try makeHydrationService(sharing: sharing, gate: gate)
        await sut.start()
        let hasReturned = ReturnFlag()
        let wait = Task {
            await sut.waitUntilHydratedOrUnavailable()
            hasReturned.value = true
        }
        sharing.availabilitySubject.send(.opening(isDownloading: false))
        // Asserting that the wait did not return while the document is opening: give it time to.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(hasReturned.value)

        sharing.availabilitySubject.send(.unavailable(.timedOut))
        await wait.value

        let access = await gate.access
        XCTAssertEqual(access, .refusing(.unavailable(.timedOut)), "writes are refused before waiters run")
    }

    func testWaitUntilHydratedOrUnavailable_ReturnsAfterHydration() async throws {
        let sharing = MockCloudSharing()
        let sut = try makeHydrationService(sharing: sharing, gate: SyncWriteGate(access: .holding))
        await sut.start()

        sharing.availabilitySubject.send(.available)
        await sut.waitUntilHydratedOrUnavailable()
        await sut.waitUntilHydrated()
    }

    func testWaitUntilHydratedOrUnavailable_DuringARetry_ReturnsRightAway_LikeTheGateRefuses() async throws {
        let sharing = MockCloudSharing()
        let gate = SyncWriteGate(access: .holding)
        let sut = try makeHydrationService(sharing: sharing, gate: gate)
        await sut.start()
        sharing.availabilitySubject.send(.unavailable(.timedOut))
        await sut.waitUntilHydratedOrUnavailable()

        sharing.availabilitySubject.send(.opening(isDownloading: false))
        await sut.waitUntilHydratedOrUnavailable()

        let access = await gate.access
        XCTAssertEqual(access, .refusing(.unavailable(.timedOut)), "a retry keeps refusing writes")
    }

    func testWaitUntilHydratedOrUnavailable_EndsOnCancellation() async throws {
        let sharing = MockCloudSharing()
        let sut = try makeHydrationService(sharing: sharing, gate: SyncWriteGate(access: .holding))
        await sut.start()
        sharing.availabilitySubject.send(.opening(isDownloading: false))
        let hasReturned = ReturnFlag()
        let wait = Task {
            await sut.waitUntilHydratedOrUnavailable()
            hasReturned.value = true
        }
        // Asserting that the wait did not return while the document is opening: give it time to.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(hasReturned.value)

        wait.cancel()
        await wait.value

        XCTAssertTrue(hasReturned.value, "a cancelled wait returns although the document never opened")
    }
}

// MARK: - Private Methods

private extension WriteAccessTests {
    func waitForAccess(_ gate: SyncWriteGate, _ expected: SyncWriteGate.Access) async {
        var access = await gate.access
        for _ in 0..<200 where access != expected {
            // Polls the gate actor's state, which `waitUntil` (synchronous, main actor) can't read.
            try? await Task.sleep(for: .milliseconds(10))
            access = await gate.access
        }
        XCTAssertEqual(access, expected)
    }

    func makeCategoryRepository(
        store: LocalStore,
        storage: MockSyncableStorage,
        gate: SyncWriteGate
    ) -> CategoryRepositorySQLiteImpl {
        CategoryRepositorySQLiteImpl(
            store: store,
            automergeStorage: storage,
            analytics: NoOpAnalyticsService(),
            writeGate: gate
        )
    }

    func makeHydrationService(
        sharing: MockCloudSharing,
        gate: SyncWriteGate,
        store: LocalStore? = nil,
        categoryRepository: CategoryRepository = MockCategoryRepository(),
        storage: MockSyncableStorage = MockSyncableStorage()
    ) throws -> LocalStoreHydrationService {
        let suiteName = "WriteAccessTests-\(UUID().uuidString)"
        return LocalStoreHydrationService(
            store: try store ?? LocalStore.inMemory(),
            automergeStorage: storage,
            cloudSharing: sharing,
            analytics: NoOpAnalyticsService(),
            categoryRepository: categoryRepository,
            accountRepository: MockAccountRepository(),
            transactionRepository: MockTransactionRepository(),
            favoriteRepository: MockFavoriteRepository(),
            budgetLineRepository: MockBudgetLineRepository(),
            merchantCategoryRepository: MockMerchantCategoryRepository(),
            writeGate: gate,
            userDefaults: UserDefaultsStorage(defaults: Foundation.UserDefaults(suiteName: suiteName)!)
        )
    }
}

/// Whether a waiting task has returned, read by the test on the main actor.
@MainActor
private final class ReturnFlag {
    var value = false
}
