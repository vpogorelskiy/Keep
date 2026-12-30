@testable import AutomergeStore
import CoreDomain
import Foundation
import StorageApi
import XCTest

/// Replacing the local document with a copy or an empty one, and the copies of a file that can't be merged.
final class LocalDocumentReplacementTests: XCTestCase {
    private var directory: URL!
    private var provider: PlainFileSpaceFileProvider!
    private var analytics: SpyAnalyticsService!
    private var store: AutomergeStoreImpl!

    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        provider = PlainFileSpaceFileProvider(localFileURL: directory.appendingPathComponent("local.keep"))
        analytics = SpyAnalyticsService()
        store = AutomergeStoreImpl.makeForTesting(analytics: analytics, fileProvider: provider)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
        try await super.tearDown()
    }

    func testOpenCopyLocally_TheCopyCantBeOpened_PutsTheLocalFileBack() async throws {
        try await store.configure()
        try await store.save(makeAccount("mine"), id: "mine")
        let before = try Data(contentsOf: provider.localFileURL)
        let copyURL = try makeCopy()
        provider.failsOpeningReplacedFiles = true

        do {
            try await store.openCopyLocally(from: copyURL)
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertNotNil(error as? DocumentOpenError)
        }

        XCTAssertEqual(try Data(contentsOf: provider.localFileURL), before)
        let accounts = try await store.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["mine"])
        XCTAssertEqual(store.documentAvailability, .available)
    }

    /// It has the copy's path: writing on close would bring the old data back.
    func testOpenCopyLocally_ClosesTheOldLocalFileWithoutWriting() async throws {
        try await store.configure()
        try await store.save(makeAccount("mine"), id: "mine")
        let previous = try XCTUnwrap(provider.files.last)
        let copyURL = try makeCopy()

        try await store.openCopyLocally(from: copyURL)

        XCTAssertTrue(previous.isClosedDiscardingChanges)
        let accounts = try await store.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), [])
    }

    func testResetToNewDocument_RemovesTheKeptChangesOfEveryFile() async throws {
        try await store.configure()

        try await store.resetToNewDocument()

        XCTAssertEqual(provider.removedKeptChanges, 1)
    }

    func testMoveToLocal_RemovesNoKeptChangesOfOtherFiles() async throws {
        try await store.configure()
        try await store.configureSharedFile(destinationURL: try store.writeNewDocument(name: "shared"))

        try await store.moveSharedDocumentToLocal()

        XCTAssertEqual(provider.removedKeptChanges, 0)
    }

    func testConfigure_AConflictCopyCantBeMerged_TracksItAndOpens() async throws {
        provider.conflictCopiesOfNextFile = [Data("broken".utf8)]

        try await store.configure()

        XCTAssertEqual(store.documentAvailability, .available)
        XCTAssertEqual(analytics.recordedErrorMetadata, [["layer": "automerge", "operation": "read"]])
        XCTAssertEqual(provider.files.last?.discardedConflictCopies, 0)
    }
}

// MARK: - Private Methods

private extension LocalDocumentReplacementTests {
    func makeAccount(_ id: String) -> Account {
        Account(id: id, name: id, type: .cash, currencyCode: "USD", initialBalance: 0, transactionsBalance: 0)
    }

    /// A file with an empty space.
    func makeCopy() throws -> URL {
        let url = directory.appendingPathComponent("other.keep")
        try DocumentSchema.makeEmptyDocument().save().write(to: url)
        return url
    }
}
