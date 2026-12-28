import AutomergeStoreApi
import Foundation
import StorageApi
import XCTest
@testable import LocalFileStorage

final class LocalSpaceFileProviderTests: XCTestCase {
    private var directory: URL!
    private var provider: LocalSpaceFileProvider!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        provider = LocalSpaceFileProvider(
            directory: directory.appendingPathComponent("space", isDirectory: true),
            temporaryDirectory: directory.appendingPathComponent("temp", isDirectory: true)
        )
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func test_currentFile_createsAMissingFileWithTheInitialContents() async throws {
        let (file, isShared) = try await provider.currentFile(initialContents: Data("new".utf8), onDownloading: {})

        XCTAssertFalse(isShared)
        XCTAssertEqual(file.url.lastPathComponent, "keep.keep")
        XCTAssertEqual(provider.localFileContents(), Data("new".utf8))
    }

    func test_currentFile_leavesAnExistingFileAsItIs() async throws {
        _ = try await provider.currentFile(initialContents: Data("first".utf8), onDownloading: {})
        _ = try await provider.currentFile(initialContents: Data("second".utf8), onDownloading: {})

        XCTAssertEqual(provider.localFileContents(), Data("first".utf8))
    }

    func test_write_replacesTheBytesAndTheNextOpenReadsThem() async throws {
        let delegate = FakeDelegate()
        let (file, _) = try await provider.currentFile(initialContents: Data("old".utf8), onDownloading: {})
        file.delegate = delegate
        delegate.contentsForWrite = Data("changed".utf8)

        let result = try await file.write(expecting: nil)
        let (reopened, _) = try await provider.currentFile(initialContents: Data(), onDownloading: {})
        reopened.delegate = delegate
        _ = try await reopened.open()

        XCTAssertEqual(result, .written(nil))
        XCTAssertEqual(delegate.openedContents, Data("changed".utf8))
    }

    func test_write_whenTheDocumentCantBeSerialized_keepsTheFile() async throws {
        let delegate = FakeDelegate()
        let (file, _) = try await provider.currentFile(initialContents: Data("old".utf8), onDownloading: {})
        file.delegate = delegate
        delegate.contentsForWrite = nil

        do {
            _ = try await file.write(expecting: nil)
            XCTFail("expected the write to fail")
        } catch {
            XCTAssertEqual(provider.localFileContents(), Data("old".utf8))
        }
    }

    func test_open_ofADeletedFile_isMissing() async throws {
        let (file, _) = try await provider.currentFile(initialContents: Data("old".utf8), onDownloading: {})
        try FileManager.default.removeItem(at: file.url)

        do {
            _ = try await file.open()
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(provider.openError(from: error), .missing)
        }
        let recheck = await file.recheck(knownVersion: nil)
        XCTAssertEqual(recheck, .lost(.missing))
    }

    func test_compactOpenFile_writesOnlyWhenTheDocumentAsksForIt() async throws {
        let delegate = FakeDelegate()
        let (file, _) = try await provider.currentFile(initialContents: Data("appended".utf8), onDownloading: {})
        file.delegate = delegate
        delegate.contentsForWrite = Data("compact".utf8)

        provider.compactOpenFile()
        XCTAssertEqual(provider.localFileContents(), Data("appended".utf8))

        delegate.shouldCompact = true
        provider.compactOpenFile()
        XCTAssertEqual(provider.localFileContents(), Data("compact".utf8))
    }

    func test_replaceLocalFile_keepingBackup_copiesTheOldFile() async throws {
        _ = try await provider.currentFile(initialContents: Data("old".utf8), onDownloading: {})

        _ = try provider.replaceLocalFile(with: Data("rebuilt".utf8), keepingBackup: true)

        let backup = provider.localFileURL.deletingLastPathComponent().appendingPathComponent("keep.backup.keep")
        XCTAssertEqual(try Data(contentsOf: backup), Data("old".utf8))
        XCTAssertEqual(provider.localFileContents(), Data("rebuilt".utf8))
    }

    func test_restoreLocalFile_withNothingToRestore_removesTheFile() async throws {
        _ = try await provider.currentFile(initialContents: Data("old".utf8), onDownloading: {})

        provider.restoreLocalFile(nil)

        XCTAssertNil(provider.localFileContents())
    }

    func test_linking_isNotSupported() {
        XCTAssertFalse(provider.hasLink)
        XCTAssertThrowsError(try provider.link(provider.localFileURL)) { error in
            XCTAssertEqual(error as? LocalSpaceFileError, .linkingNotSupported)
        }
    }
}

// MARK: - FakeDelegate

private final class FakeDelegate: SpaceFileDelegate {
    var openedContents: Data?
    /// `nil` fails the write.
    var contentsForWrite: Data?
    var shouldCompact = false

    func spaceFileDidOpen(with contents: Data) throws {
        openedContents = contents
    }

    func spaceFileDidReceiveRemoteContents(_ contents: Data) throws {}

    func spaceFileDidDetectConflictCopies() {}

    func spaceFileNeedsWrite() {}

    func spaceFileContentsForWrite() throws -> Data {
        guard let contentsForWrite else { throw DocumentOpenError.readFailed(description: "test") }
        return contentsForWrite
    }

    func spaceFileShouldCompactBeforeSuspending() -> Bool {
        shouldCompact
    }
}
