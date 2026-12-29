import AutomergeStoreApi
import CoreUtilities
@testable import DocumentFileStorage
import Foundation
import StorageApi
import XCTest

final class DocumentSpaceFileProviderTests: XCTestCase {
    private let first = URL(string: "content://documents/first.keep")!
    private let second = URL(string: "content://documents/second.keep")!
    private var directory: URL!
    private var access: FakeDocumentAccess!
    private var userDefaultsStorage: MockUserDefaultsStorage!
    private var localProvider: StubLocalProvider!
    private var provider: DocumentSpaceFileProvider!
    /// The open file holds its delegate weakly.
    private var openDelegate: FakeSpaceFileDelegate?

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        access = FakeDocumentAccess()
        access.put(Data("first.".utf8), at: first)
        access.put(Data("second.".utf8), at: second)
        userDefaultsStorage = MockUserDefaultsStorage()
        localProvider = StubLocalProvider()
        provider = makeProvider()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func test_currentFile_withoutALink_isTheLocalFile() async throws {
        let (file, isShared) = try await provider.currentFile(initialContents: Data(), onDownloading: {})

        XCTAssertFalse(isShared)
        XCTAssertEqual(file.url, localProvider.localFileURL)
    }

    func test_currentFile_afterARestart_isTheLinkedDocument() async throws {
        try provider.link(first)

        let (file, isShared) = try await makeProvider().currentFile(initialContents: Data(), onDownloading: {})

        XCTAssertTrue(isShared)
        XCTAssertEqual(file.url, first)
        XCTAssertTrue(access.persisted.contains(first))
    }

    func test_currentFile_whenTheAccessIsGone_failsAndKeepsTheLink() async throws {
        try provider.link(first)
        access.revokeAccess(to: first)

        do {
            _ = try await provider.currentFile(initialContents: Data(), onDownloading: {})
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .accessDenied)
        }
        XCTAssertEqual(provider.linkedFileURL, first)
    }

    func test_link_whenTheAccessCantBeKept_keepsTheOldLink() throws {
        try provider.link(first)
        access.failure = .accessDenied

        XCTAssertThrowsError(try provider.link(second))

        XCTAssertEqual(provider.linkedFileURL, first)
        XCTAssertTrue(access.persisted.contains(first))
    }

    func test_link_toAnotherDocument_releasesTheOldOneOnceItIsClosed() async throws {
        let (file, delegate) = try await openLinkedFile()
        delegate.contents = Data("first.changed.".utf8)
        file.setNeedsWrite()

        try provider.link(second)
        XCTAssertTrue(access.persisted.contains(first), "closing may still write")
        await file.close()

        XCTAssertEqual(access.contents(of: first), Data("first.changed.".utf8))
        XCTAssertEqual(access.persisted, [second])
        XCTAssertNil(workingCopies.contents(for: first))
    }

    func test_link_toAnotherDocument_keepsChangesTheOldOneNeverGot() async throws {
        let (file, delegate) = try await openLinkedFile()
        delegate.contents = Data("first.changed.".utf8)
        access.writeFailure = .unavailable(description: "offline")
        _ = try? await file.write(expecting: nil)

        try provider.link(second)
        await file.close()

        XCTAssertEqual(workingCopies.contents(for: first), Data("first.changed.".utf8))
    }

    func test_link_toTheSameDocumentAgainBeforeItClosed_keepsTheAccess() async throws {
        let (file, _) = try await openLinkedFile()

        try provider.link(second)
        try provider.link(first)
        await file.close()

        XCTAssertEqual(access.persisted, [first])
    }

    func test_unlink_removesTheLinkTheAccessAndTheCopies() async throws {
        let (file, delegate) = try await openLinkedFile()
        delegate.contents = Data("first.changed.".utf8)
        _ = try await file.write(expecting: nil)
        XCTAssertNotNil(workingCopies.contents(for: first))

        provider.unlink()
        file.setNeedsWrite()
        await file.close()

        XCTAssertFalse(provider.hasLink)
        XCTAssertNil(provider.linkedFileURL)
        XCTAssertTrue(access.persisted.isEmpty)
        XCTAssertNil(workingCopies.contents(for: first), "the copy the last write made is gone too")
    }

    func test_compactOpenFile_asksForAWriteOnlyWhenTheDocumentWantsIt() async throws {
        let (file, delegate) = try await openLinkedFile()

        provider.compactOpenFile()
        XCTAssertEqual(delegate.needsWriteCount, 0)
        delegate.shouldCompact = true
        provider.compactOpenFile()

        XCTAssertEqual(delegate.needsWriteCount, 1)
        XCTAssertTrue(file.isOpen)
    }

    func test_openError_saysWhatHappenedToTheDocument() {
        XCTAssertEqual(provider.openError(from: DocumentAccessError.notFound), .missing)
        XCTAssertEqual(provider.openError(from: DocumentAccessError.accessDenied), .accessDenied)
        XCTAssertEqual(
            provider.openError(from: DocumentAccessError.unavailable(description: "offline")),
            .readFailed(description: "offline")
        )
    }

    func test_createLinkedFile_isNotSupported() {
        XCTAssertThrowsError(try provider.createLinkedFile(in: first, fileName: "a", contents: Data())) { error in
            XCTAssertEqual(error as? DocumentSpaceFileError, .foldersNotSupported)
        }
    }
}

// MARK: - Helpers

private extension DocumentSpaceFileProviderTests {
    var workingCopies: WorkingCopyStore {
        WorkingCopyStore(directory: directory)
    }

    func makeProvider() -> DocumentSpaceFileProvider {
        DocumentSpaceFileProvider(
            localProvider: localProvider,
            access: access,
            workingCopyDirectory: directory,
            userDefaultsStorage: userDefaultsStorage
        )
    }

    func openLinkedFile() async throws -> (DocumentSpaceFile, FakeSpaceFileDelegate) {
        try provider.link(first)
        let current = try await provider.currentFile(initialContents: Data(), onDownloading: {})
        let file = try XCTUnwrap(current.file as? DocumentSpaceFile)
        let delegate = FakeSpaceFileDelegate()
        file.delegate = delegate
        _ = try await file.open()
        openDelegate = delegate
        return (file, delegate)
    }
}

// MARK: - StubLocalProvider

private final class StubLocalProvider: SpaceFileProvider {
    let localFileURL = URL(fileURLWithPath: "/local/keep.keep")
    var linkedFileURL: URL? { nil }
    var hasLink: Bool { false }

    func currentFile(
        initialContents: Data,
        onDownloading: @escaping () -> Void
    ) async throws -> (file: SpaceFile, isShared: Bool) {
        (StubFile(url: localFileURL), false)
    }

    func existingFile(
        at url: URL,
        onDownloading: @escaping () -> Void
    ) async throws -> SpaceFile {
        StubFile(url: url)
    }

    func createLinkedFile(
        in folderURL: URL,
        fileName: String,
        contents: Data
    ) throws -> SpaceFile {
        StubFile(url: folderURL)
    }

    func linkFile(at url: URL) throws -> SpaceFile { StubFile(url: url) }
    func link(_ url: URL) throws {}
    func unlink() {}

    func replaceLocalFile(
        with contents: Data,
        keepingBackup: Bool
    ) throws -> SpaceFile {
        StubFile(url: localFileURL)
    }

    func localFileContents() -> Data? { nil }
    func restoreLocalFile(_ contents: Data?) {}
    func writeTemporaryCopy(_ contents: Data) throws -> URL { localFileURL }

    func writeNewDocument(
        name: String,
        contents: Data
    ) throws -> URL {
        localFileURL
    }

    func openError(from error: Error) -> DocumentOpenError {
        .readFailed(description: "local")
    }
}

private final class StubFile: SpaceFile {
    let url: URL
    weak var delegate: SpaceFileDelegate?

    init(url: URL) {
        self.url = url
    }

    func open() async throws -> SpaceFileVersion? { nil }
    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult { .written(nil) }
    func setNeedsWrite() {}
    func conflictCopies() throws -> [SpaceFileConflictCopy] { [] }
    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {}
    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck { .unchanged }
    func close() async {}
    func closeDiscardingChanges() async {}
}
