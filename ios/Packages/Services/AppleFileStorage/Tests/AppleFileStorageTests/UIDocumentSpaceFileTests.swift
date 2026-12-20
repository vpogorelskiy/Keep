@testable import AppleFileStorage
import AutomergeStoreApi
import StorageApi
import XCTest

/// A file opened through `UIDocument`: bytes in and out through the delegate, conflict copies,
/// re-checks. The bytes are opaque here: no Automerge.
final class UIDocumentSpaceFileTests: XCTestCase {
    var tempDirectory: URL!
    var versions: FakeConflictVersionProvider!

    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        versions = FakeConflictVersionProvider()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        versions = nil
        super.tearDown()
    }

    func testOpen_HandsTheBytesToTheDelegateAndReturnsAVersion() async throws {
        let url = try writeFile("space", contents: Data("file bytes".utf8))
        let delegate = FakeSpaceFileDelegate()
        let sut = makeFile(url)
        sut.delegate = delegate

        let version = try await sut.open()

        XCTAssertEqual(delegate.openedContents, Data("file bytes".utf8))
        XCTAssertNotNil(version)
        await sut.close()
    }

    func testOpen_DelegateRejectsTheBytes_ThrowsItsErrorAndLeavesTheFile() async throws {
        let bytes = Data("not a space".utf8)
        let url = try writeFile("space", contents: bytes)
        let delegate = FakeSpaceFileDelegate()
        delegate.openError = DocumentOpenError.unreadable(description: "bad")
        let sut = makeFile(url)
        sut.delegate = delegate

        do {
            _ = try await sut.open()
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .unreadable(description: "bad"))
        }
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testWrite_WritesTheDelegatesBytesWhateverVersionIsExpected() async throws {
        let url = try writeFile("space", contents: Data("old".utf8))
        let delegate = FakeSpaceFileDelegate()
        delegate.contentsToWrite = Data("new".utf8)
        let sut = makeFile(url)
        sut.delegate = delegate
        _ = try await sut.open()

        let result = try await sut.write(expecting: SpaceFileVersion("some other version"))

        guard case .written(let version) = result else { return XCTFail("expected .written, got \(result)") }
        XCTAssertNotNil(version)
        XCTAssertEqual(try Data(contentsOf: url), Data("new".utf8))
        await sut.close()
    }

    func testWrite_FileDeletedWhileOpen_FailsWithoutRecreatingIt() async throws {
        let url = try writeFile("space", contents: Data("old".utf8))
        let sut = makeFile(url)
        let delegate = FakeSpaceFileDelegate()
        sut.delegate = delegate
        _ = try await sut.open()
        try FileManager.default.removeItem(at: url)

        var writeError: Error?
        do {
            _ = try await sut.write(expecting: nil)
        } catch {
            writeError = error
        }

        XCTAssertNotNil(writeError, "a deleted file isn't saved over")
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        await sut.closeDiscardingChanges()
    }

    func testConflictCopies_ReadsEveryCopyAndDiscardMarksThemResolved() throws {
        let url = tempDirectory.appendingPathComponent("space.keep")
        let first = try versions.addVersion(of: url, contents: Data("first".utf8), in: tempDirectory)
        let second = try versions.addVersion(of: url, contents: Data("second".utf8), in: tempDirectory)
        let sut = makeFile(url)

        let copies = try sut.conflictCopies()
        try sut.discardConflictCopies(copies)

        XCTAssertEqual(copies.map(\.contents), [Data("first".utf8), Data("second".utf8)])
        XCTAssertEqual(versions.removedURLs, [url])
        XCTAssertTrue(first.isResolved)
        XCTAssertTrue(second.isResolved)
    }

    func testConflictCopies_UnreadableCopy_ThrowsAndRemovesNothing() {
        let url = tempDirectory.appendingPathComponent("space.keep")
        let missing = FakeConflictVersion(url: tempDirectory.appendingPathComponent("gone.keep"))
        versions.versions[url] = [missing]
        let sut = makeFile(url)

        XCTAssertThrowsError(try sut.conflictCopies())
        XCTAssertTrue(versions.removedURLs.isEmpty)
        XCTAssertFalse(missing.isResolved)
    }

    func testConflictCopies_None_IsEmpty() throws {
        let sut = makeFile(tempDirectory.appendingPathComponent("space.keep"))

        XCTAssertTrue(try sut.conflictCopies().isEmpty)
    }

    func testRecheck_DeletedFile_IsLost() async throws {
        let url = try writeFile("space", contents: Data("bytes".utf8))
        let sut = makeFile(url)
        try FileManager.default.removeItem(at: url)

        let result = await sut.recheck(knownVersion: nil)

        XCTAssertEqual(result, .lost(.missing))
    }

    func testRecheck_ChangedFile_ReturnsItsBytesAndThenIsUnchangedAtThatVersion() async throws {
        let url = try writeFile("space", contents: Data("bytes".utf8))
        let sut = makeFile(url)

        let first = await sut.recheck(knownVersion: nil)

        guard case .changed(let contents, let version) = first else { return XCTFail("expected .changed, got \(first)") }
        XCTAssertEqual(contents, Data("bytes".utf8))
        let second = await sut.recheck(knownVersion: version)
        XCTAssertEqual(second, .unchanged)
    }

    func testRecheck_ViewOnlyShare_IsLost() async throws {
        let url = try writeFile("space", contents: Data("bytes".utf8))
        let sut = UIDocumentSpaceFile(
            url: url,
            scopedAccess: nil,
            conflictVersions: versions,
            fileAccessor: DocumentFileAccessor(sharedPermission: { _ in .readOnly })
        )

        let result = await sut.recheck(knownVersion: nil)

        XCTAssertEqual(result, .lost(.accessDenied))
    }

    func testOpenError_MapsUIDocumentFailures() {
        XCTAssertEqual(UIDocumentSpaceFile.openError(from: KeepDocumentError.invalidData), .unreadable(description: "not a data file"))
        XCTAssertEqual(UIDocumentSpaceFile.openError(from: DocumentOpenError.unreadable(description: "x")), .unreadable(description: "x"))
        XCTAssertEqual(UIDocumentSpaceFile.openError(from: CocoaError(.fileReadNoSuchFile)), .missing)
        XCTAssertEqual(UIDocumentSpaceFile.openError(from: nil), .readFailed(description: "UIDocument.open failed without an error"))
    }
}

// MARK: - Private Methods

private extension UIDocumentSpaceFileTests {
    func makeFile(_ url: URL) -> UIDocumentSpaceFile {
        UIDocumentSpaceFile(
            url: url,
            scopedAccess: nil,
            conflictVersions: versions,
            fileAccessor: DocumentFileAccessor()
        )
    }

    func writeFile(
        _ name: String,
        contents: Data
    ) throws -> URL {
        let url = tempDirectory.appendingPathComponent("\(name).keep")
        try contents.write(to: url)
        return url
    }
}
