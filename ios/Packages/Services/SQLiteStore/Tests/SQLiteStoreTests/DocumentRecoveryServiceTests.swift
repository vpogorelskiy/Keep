import CoreDomain
import Foundation
import StorageApi
@testable import SQLiteStore
import XCTest

@MainActor
final class DocumentRecoveryServiceTests: XCTestCase {
    func testRebuild_WritesEveryEntityInTheLocalStore() async throws {
        let (sut, rebuilding, _) = try makeSUT()

        _ = try await sut.prepareNewSharedFile()

        XCTAssertEqual(rebuilding.addedIds["Transaction"], ["t1"])
        XCTAssertEqual(rebuilding.addedIds["SpendingCategory"], ["c1"])
        XCTAssertEqual(rebuilding.addedIds["Account"], ["a1"])
        XCTAssertEqual(rebuilding.addedIds["RecurringRule"], [], "only shared rules, and the store has none")
        XCTAssertEqual(Set(rebuilding.addedIds["BudgetLine"] ?? []), [BudgetLine.incomeId, "c1"])
        XCTAssertEqual(rebuilding.addedIds["MerchantCategory"], ["lidl"])
    }

    func testUseLocalStorage_SnapshotsTheRebuildBeforeAdoptingIt() async throws {
        let (sut, rebuilding, _) = try makeSUT()

        try await sut.useLocalStorageFromThisDevice()

        XCTAssertEqual(rebuilding.log, ["make", "snapshot-data", "adopt-local"])
    }

    func testUseLocalStorage_FailedSnapshot_StopsBeforeReplacingTheFile() async throws {
        let (sut, rebuilding, _) = try makeSUT()
        rebuilding.snapshotError = NSError(domain: "disk", code: 1)

        do {
            try await sut.useLocalStorageFromThisDevice()
            XCTFail("expected the snapshot to fail")
        } catch {}

        XCTAssertEqual(rebuilding.log, ["make"])
    }

    func testRecheck_GoesThroughTheWriteGate() async throws {
        let (sut, _, sharing) = try makeSUT()

        await sut.recheckOpenDocument()

        XCTAssertEqual(sharing.recheckCount, 1)
    }

    func testMoveToLocal_SnapshotsTheOpenDocumentFirst() async throws {
        let (sut, rebuilding, sharing) = try makeSUT()
        rebuilding.hasOpenDocument = true

        try await sut.moveToLocalStorage()

        XCTAssertEqual(rebuilding.log, ["snapshot-open"])
        XCTAssertEqual(sharing.moveToLocalCount, 1)
    }

    func testMoveToLocal_FailedSnapshot_StopsTheMove() async throws {
        let (sut, rebuilding, sharing) = try makeSUT()
        rebuilding.hasOpenDocument = true
        rebuilding.snapshotError = NSError(domain: "disk", code: 1)

        do {
            try await sut.moveToLocalStorage()
            XCTFail("expected the snapshot to fail")
        } catch {}

        XCTAssertEqual(sharing.moveToLocalCount, 0)
    }

    func testSnapshot_WithNoReadableDocument_ComesFromTheRebuild() async throws {
        let (sut, rebuilding, _) = try makeSUT()

        try await sut.snapshotCurrentData()

        XCTAssertEqual(rebuilding.log, ["make", "snapshot-data"])
    }

    func testRepairLocal_AdoptsWithoutASnapshot() async throws {
        let (sut, rebuilding, _) = try makeSUT()

        try await sut.repairLocalDocument()

        XCTAssertEqual(rebuilding.log, ["make", "adopt-local"])
    }
}

// MARK: - Private Methods

private extension DocumentRecoveryServiceTests {
    struct Deps: DocumentRecoveryServiceDeps {
        let store: LocalStore
        let documentRebuilding: DocumentRebuilding
        let cloudSharing: CloudSharingConfigurable
        let writeGate: SyncWriteGate
    }

    func makeSUT() throws -> (DocumentRecoveryService, FakeRebuilding, MockCloudSharing) {
        let store = try LocalStore.inMemory()
        try store.writer.write { db in
            try AccountRecord.from(Account(id: "a1", name: "Cash", type: .cash, currencyCode: "EUR")).insert(db)
            try CategoryRecord.from(SpendingCategory(id: "c1", name: "Food")).insert(db)
            try BudgetLineRecord.from(.income(amount: 4_000, currencyCode: "EUR")).insert(db)
            try BudgetLineRecord.from(.category("c1", amount: 500, currencyCode: "EUR")).insert(db)
            try MerchantCategoryRecord.from(MerchantCategory(id: "lidl", merchant: "Lidl", categoryId: "c1")).insert(db)
            try TransactionRecord.write(
                Transaction(
                    id: "t1",
                    type: .expense,
                    fromAmount: 10,
                    toAmount: 0,
                    fromAccountId: "a1",
                    toAccountId: "",
                    date: Date(timeIntervalSince1970: 1_700_000_000),
                    tags: []
                ),
                in: db
            )
        }
        let rebuilding = FakeRebuilding()
        let sharing = MockCloudSharing()
        let sut = DocumentRecoveryService(
            deps: Deps(
                store: store,
                documentRebuilding: rebuilding,
                cloudSharing: sharing,
                writeGate: SyncWriteGate()
            )
        )
        return (sut, rebuilding, sharing)
    }
}

private final class FakeRebuilding: DocumentRebuilding, RebuildDocumentWriting {
    var hasOpenDocument = false
    var snapshotError: Error?
    private(set) var log: [String] = []
    private(set) var addedIds: [String: [String]] = [:]

    func add<T: Codable>(_ items: [(entity: T, id: String)]) throws {
        addedIds[String(describing: T.self), default: []].append(contentsOf: items.map(\.id))
    }

    func makeRebuiltDocument(_ populate: @escaping (RebuildDocumentWriting) throws -> Void) async throws -> Data {
        log.append("make")
        try populate(self)
        return Data([1])
    }

    func adoptRebuiltDocumentLocally(_ data: Data) async throws { log.append("adopt-local") }
    func writeRebuiltDocumentToTemporaryFile(_ data: Data) throws -> URL { URL(fileURLWithPath: "/tmp/new.keep") }
    func adoptRebuiltSharedFile(at url: URL) async throws { log.append("adopt-shared") }

    func saveSnapshotOfOpenDocument() throws -> Bool {
        guard hasOpenDocument else { return false }
        if let snapshotError { throw snapshotError }
        log.append("snapshot-open")
        return true
    }

    func saveSnapshot(_ data: Data) throws {
        if let snapshotError { throw snapshotError }
        log.append("snapshot-data")
    }

    func deleteExpiredSnapshots() {}
    func deleteAllSnapshots() {}
}
