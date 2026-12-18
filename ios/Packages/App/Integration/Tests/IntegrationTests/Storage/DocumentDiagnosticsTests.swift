#if ALLOW_IAP_BYPASS
@testable import AppleFileStorage
@testable import AutomergeStore
import CoreDomain
import CoreUtilities
import StorageApi
import XCTest

/// The document diagnostics behind the Data Store Inspector: file facts, live and
/// tombstoned ids per collection, and the guarantee that a diagnostics pass never writes.
final class DocumentDiagnosticsTests: XCTestCase {
    var sut: AutomergeStoreImpl!
    var tempDirectory: URL!
    var testFileURL: URL!
    var fileManager: FileManager!
    var mockDefaults: MockUserDefaultsStorage!

    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        fileManager = FileManager.default
        mockDefaults = MockUserDefaultsStorage()
        tempDirectory = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? fileManager.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        testFileURL = tempDirectory.appendingPathComponent("test.\(AutomergeDocumentFileNaming.fileExtension)")
        sut = makeStore(at: testFileURL)
    }

    override func tearDown() {
        sut = nil
        if let tempDirectory = tempDirectory {
            try? fileManager.removeItem(at: tempDirectory)
        }
        super.tearDown()
    }

    // MARK: - Tests

    func testDocumentDiagnostics_ReportsFileFacts() async throws {
        try await sut.configure()
        try await sut.save(account(id: "cash"), id: "cash")

        let diagnostics = try XCTUnwrap(sut.documentDiagnostics())
        let fileSizeBytes = try XCTUnwrap(diagnostics.fileSizeBytes)

        XCTAssertEqual(diagnostics.fileURL, testFileURL)
        XCTAssertGreaterThan(fileSizeBytes, 0)
        XCTAssertEqual(diagnostics.formatVersion, DocumentSchema.currentFormatVersion)
    }

    func testDocumentDiagnostics_ReturnsNilWithoutAnOpenDocument_AndNeverOpensOne() async throws {
        XCTAssertNil(try sut.documentDiagnostics())
        // An open would have created the sandbox file.
        XCTAssertFalse(fileManager.fileExists(atPath: testFileURL.path))
    }

    func testLiveAndTombstoneIds_PerCollection() async throws {
        try await sut.configure()
        try await sut.save(account(id: "cash"), id: "cash")
        try await sut.save(account(id: "bank"), id: "bank")
        try await sut.save(transaction(id: "t1"), id: "t1")
        try await sut.delete(id: "cash", type: Account.self)
        try await sut.delete(id: "t1", type: Transaction.self)

        XCTAssertEqual(try sut.liveEntityIds(collection: .account), ["bank"] as Set<String>)
        XCTAssertEqual(try sut.tombstoneIds(collection: .account), ["cash"] as Set<String>)
        XCTAssertEqual(try sut.liveEntityIds(collection: .transaction), [] as Set<String>)
        XCTAssertEqual(try sut.tombstoneIds(collection: .transaction), ["t1"] as Set<String>)
        XCTAssertEqual(try sut.liveEntityIds(collection: .spendingCategory), [] as Set<String>)
    }

    func testRestoreDeleted_RemovesTheTombstone() async throws {
        try await sut.configure()
        try await sut.save(account(id: "cash"), id: "cash")
        try await sut.delete(id: "cash", type: Account.self)
        XCTAssertEqual(try sut.tombstoneIds(collection: .account), ["cash"] as Set<String>)

        try await sut.restoreDeleted(ids: ["cash"], type: Account.self)

        XCTAssertEqual(try sut.tombstoneIds(collection: .account), [] as Set<String>)
    }

    func testDiagnostics_LeaveHeadsAndFileBytesUnchanged() async throws {
        try await sut.configure()
        try await sut.save(account(id: "cash"), id: "cash")
        try await sut.save(transaction(id: "t1"), id: "t1")
        let headsBefore = try XCTUnwrap(sut.documentVersion)
        let bytesBefore = try Data(contentsOf: testFileURL)

        XCTAssertNotNil(try sut.documentDiagnostics())
        for collection in DocumentCollection.allCases {
            _ = try sut.liveEntityIds(collection: collection)
            _ = try sut.tombstoneIds(collection: collection)
        }

        XCTAssertEqual(sut.documentVersion, headsBefore)
        XCTAssertEqual(try Data(contentsOf: testFileURL), bytesBefore)
    }
}

// MARK: - Private Methods

private extension DocumentDiagnosticsTests {
    func makeStore(at url: URL) -> AutomergeStoreImpl {
        AutomergeStoreImpl.appleFiles(
            fileURLOverride: url,
            bookmarks: BookmarkStore(userDefaultsStorage: mockDefaults),
            documentFileManager: DocumentFileManager(fileManager: fileManager)
        )
    }

    func account(id: String) -> Account {
        Account(id: id, name: "Account \(id)", type: .cash, currencyCode: "USD")
    }

    func transaction(id: String) -> Transaction {
        let date = Date(timeIntervalSince1970: 1_790_000_000)
        return Transaction(
            id: id,
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            notes: "note \(id)",
            date: date,
            createdAt: date,
            updatedAt: date
        )
    }
}
#endif
