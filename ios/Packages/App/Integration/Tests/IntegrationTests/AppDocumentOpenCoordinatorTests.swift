import AutomergeStoreApi
import CoreUtilities
import SharedAccessApi
import StorageApi
import TestSupport
import UIKit
import XCTest
@testable import Integration

@MainActor
final class AppDocumentOpenCoordinatorTests: XCTestCase {
    private var store: FakeAutomergeStore!
    private var sharing: FakeCloudSharing!
    private var recovery: FakeDocumentRecovery!

    override func setUp() async throws {
        try await super.setUp()
        sharing = FakeCloudSharing()
        store = FakeAutomergeStore(sharing: sharing)
        recovery = FakeDocumentRecovery()
    }

    func testFailedOpen_WithALink_IsAFileProblem() async {
        sharing.hasSharedFileLink = true
        store.failure = .missing
        let sut = makeSUT()

        sut.start()

        await waitUntil { sut.recoverySituation == .fileProblem }
        // A shared file is never replaced by a local rebuild: that would unlink the shared space.
        XCTAssertEqual(recovery.log, ["deleteExpired"])
    }

    func testEveryKindOfFailure_IsTheSameCase() async {
        sharing.hasSharedFileLink = true
        for failure: DocumentOpenError in [.timedOut, .unreadable(description: "bad"), .downloadFailed(description: "off")] {
            store.failure = failure
            let sut = makeSUT()

            sut.start()

            await waitUntil { sut.recoverySituation == .fileProblem }
        }
    }

    func testLaunchWithASharedLink_OpensWithoutAScreen() async {
        sharing.hasSharedFileLink = true
        let sut = makeSUT()

        sut.start()

        await waitUntil { sut.availability == .available }
        XCTAssertNil(sut.recoverySituation)
        XCTAssertEqual(recovery.log, ["deleteExpired"])
    }

    func testLocalFailure_RepairsWithoutAScreen() async {
        store.failure = .unreadable(description: "bad")
        recovery.onRepair = { [sharing, store] in
            store?.failure = nil
            sharing?.availability.send(.available)
        }
        let sut = makeSUT()

        sut.start()

        await waitUntil { self.recovery.log.contains("repair") && sut.availability == .available }
        XCTAssertNil(sut.recoverySituation)
    }

    func testLocalFailure_WhenRepairFails_ShowsTheScreen() async {
        store.failure = .unreadable(description: "bad")
        recovery.repairError = NSError(domain: "disk", code: 1)
        let sut = makeSUT()

        sut.start()

        await waitUntil { sut.recoverySituation == .fileProblem }
    }

    func testSituation_IsKeptWhileAnOpenRuns() async {
        sharing.hasSharedFileLink = true
        store.failure = .missing
        let sut = makeSUT()
        sut.start()
        await waitUntil { sut.recoverySituation == .fileProblem }

        sharing.availability.send(.opening(isDownloading: false))

        await waitUntil { sut.availability == .opening(isDownloading: false) }
        XCTAssertEqual(sut.recoverySituation, .fileProblem)
    }

    func testForeground_RetriesEveryFailureSilently() async {
        sharing.hasSharedFileLink = true
        store.failure = .missing
        let sut = makeSUT()
        sut.start()
        await waitUntil { sut.recoverySituation == .fileProblem }
        store.failure = nil

        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)

        await waitUntil { sut.recoverySituation == nil && store.configureCount == 2 }
    }

    func testForeground_WhilePaused_DoesNothing() async {
        sharing.hasSharedFileLink = true
        store.failure = .missing
        let sut = makeSUT()
        sut.start()
        await waitUntil { sut.recoverySituation == .fileProblem }
        sut.setAutomaticChecksPaused(true)

        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)

        // Asserting that nothing happens: let a retry start if it were going to.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(store.configureCount, 1)
    }

    func testForeground_WithAnOpenDocument_RechecksIt() async {
        sharing.hasSharedFileLink = true
        let sut = makeSUT()
        sut.start()
        await waitUntil { sut.availability == .available }

        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)

        await waitUntil { self.recovery.log.contains("recheck") }
    }

    func testForeground_PostedRightAfterStart_IsNotMissed() async {
        sharing.hasSharedFileLink = true
        sharing.availability.send(.available)
        let sut = makeSUT()
        sut.start()

        // No suspension in between: the coordinator's tasks haven't run yet.
        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)

        await waitUntil { self.recovery.log.contains("recheck") }
    }

    func testForeground_BeforeTheAvailabilityIsDelivered_ActsOnTheStoresValue() async {
        sharing.hasSharedFileLink = true
        sharing.availability.send(.available)
        sharing.holdsBackUpdates = true
        let sut = makeSUT()
        sut.start()

        NotificationCenter.default.post(name: UIApplication.willEnterForegroundNotification, object: nil)

        await waitUntil { self.recovery.log.contains("recheck") }
    }

    /// The app root and the recovery screen follow both through observation.
    func testFailedOpen_InvalidatesWhatReadTheSituationAndTheAvailability() async {
        sharing.hasSharedFileLink = true
        store.failure = .missing
        let sut = makeSUT()
        let situation = invalidation(of: "recoverySituation") { _ = sut.recoverySituation }
        let availability = invalidation(of: "availability") { _ = sut.availability }

        sut.start()

        await fulfillment(of: [situation, availability], timeout: 2)
    }

    func testRetry_ReportsWhetherTheDocumentOpened() async {
        sharing.hasSharedFileLink = true
        store.failure = .missing
        let sut = makeSUT()

        let failed = await sut.retry()
        store.failure = nil
        let succeeded = await sut.retry()

        XCTAssertFalse(failed)
        XCTAssertTrue(succeeded)
    }
}

// MARK: - Private Methods

private extension AppDocumentOpenCoordinatorTests {
    struct Deps: AppDocumentOpenCoordinatorDeps {
        let automergeStore: any AutomergeStoreApi.AutomergeStore
        let cloudSharing: CloudSharingConfigurable
        let documentRecovery: DocumentRecovering
        let forcedSituation: DocumentRecoverySituation? = nil
    }

    func makeSUT() -> AppDocumentOpenCoordinator {
        store.configureCount = 0
        return AppDocumentOpenCoordinator(deps: Deps(
            automergeStore: store,
            cloudSharing: sharing,
            documentRecovery: recovery
        ))
    }
}

// MARK: - Fakes

private final class FakeAutomergeStore: AutomergeStoreApi.AutomergeStore {
    var failure: DocumentOpenError?
    var configureCount = 0
    private let sharing: FakeCloudSharing

    init(sharing: FakeCloudSharing) {
        self.sharing = sharing
    }

    func configure() async throws {
        configureCount += 1
        if let failure {
            sharing.availability.send(.unavailable(failure))
            throw failure
        }
        sharing.availability.send(.available)
    }
}

private final class FakeCloudSharing: CloudSharingConfigurable {
    let availability = ValueBroadcast<DocumentAvailability>(.closed, bufferingPolicy: .unbounded)
    var hasSharedFileLink = false
    /// Stands in for a reader that the current value hasn't reached yet.
    var holdsBackUpdates = false
    private(set) var recheckCount = 0

    var sharingFileURL: URL? { nil }
    var documentVersion: Data? { nil }
    var documentAvailability: DocumentAvailability { availability.value }
    func documentAvailabilityUpdates() -> AsyncStream<DocumentAvailability> {
        holdsBackUpdates ? AsyncStream { _ in } : availability.updates()
    }
    func externalChanges() -> AsyncStream<DocumentChanges> { AsyncStream { $0.finish() } }

    func configureSharedFile(folderURL: URL, fileName: String) async throws {}
    func configureSharedFile(destinationURL: URL) async throws {}
    func openExistingSharedFile(url: URL) async throws {}
    func moveSharedDocumentToLocal() async throws {}
    func openCopyLocally(from url: URL) async throws {}
    func disableSharing() async throws {}
    func resetToNewDocument() async throws {}
    func writeTemporaryDocumentCopy() throws -> URL { URL(fileURLWithPath: "/tmp/a") }
    func writeNewDocument(name: String) throws -> URL { URL(fileURLWithPath: "/tmp/a") }
    func changesSinceLastReflected() -> DocumentChanges { .all }
    func markReflected(_ version: Data) {}
    func recheckOpenSharedFile() async { recheckCount += 1 }
    func cancelOpening() {}
}

@MainActor
final class FakeDocumentRecovery: DocumentRecovering {
    var repairError: Error?
    var actionError: Error?
    var onRepair: (() -> Void)?
    var preparedURL = URL(fileURLWithPath: "/tmp/new.keep")
    private(set) var log: [String] = []

    func repairLocalDocument() async throws {
        log.append("repair")
        if let repairError { throw repairError }
        onRepair?()
    }

    func moveToLocalStorage() async throws {
        log.append("moveToLocal")
        if let actionError { throw actionError }
    }

    func useLocalStorageFromThisDevice() async throws {
        log.append("useLocal")
        if let actionError { throw actionError }
    }

    func prepareNewSharedFile() async throws -> URL {
        log.append("prepare")
        if let actionError { throw actionError }
        return preparedURL
    }

    func adoptNewSharedFile(at url: URL) async throws {
        log.append("adopt")
        if let actionError { throw actionError }
    }

    func snapshotCurrentData() async throws { log.append("snapshot") }
    func deleteExpiredSnapshots() { log.append("deleteExpired") }
    func deleteAllSnapshots() { log.append("deleteAll") }
    func recheckOpenDocument() async { log.append("recheck") }
}
