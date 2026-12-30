@testable import AutomergeStore
import CoreDomain
import Foundation
import StorageApi
import XCTest

/// The link to a shared file when switching to that file fails.
@MainActor
final class SharedFileLinkTests: XCTestCase {
    private var directory: URL!
    private var provider: PlainFileSpaceFileProvider!
    private var store: AutomergeStoreImpl!

    override func setUp() async throws {
        try await super.setUp()
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        provider = PlainFileSpaceFileProvider(localFileURL: directory.appendingPathComponent("local.keep"))
        store = AutomergeStoreImpl.makeForTesting(fileProvider: provider)
        try await store.configure()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
        try await super.tearDown()
    }

    func testConfigureSharedFile_TheFileCantBeOpened_LeavesNoLink() async throws {
        await configureUnopenableFile()

        XCTAssertNil(provider.linkedFileURL)
        XCTAssertEqual(store.documentAvailability, .available)
        try await store.syncNow()
    }

    func testConfigureSharedFile_TheFileCantBeOpened_KeepsThePreviousLink() async throws {
        let first = try store.writeNewDocument(name: "first")
        try await store.configureSharedFile(destinationURL: first)

        await configureUnopenableFile()

        XCTAssertEqual(provider.linkedFileURL, first)
    }
}

// MARK: - Private Methods

private extension SharedFileLinkTests {
    func configureUnopenableFile() async {
        do {
            try await store.configureSharedFile(destinationURL: directory.appendingPathComponent("gone.keep"))
            XCTFail("expected the switch to fail")
        } catch {}
    }
}
