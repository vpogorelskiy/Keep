@testable import AppleFileStorage
import AutomergeStoreApi
import CoreUtilities
import StorageApi
import XCTest

/// Where the space file lives on Apple platforms: the local file, the bookmark link, backups.
final class AppleSpaceFileProviderTests: XCTestCase {
    var tempDirectory: URL!
    var defaults: MockUserDefaultsStorage!

    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        defaults = MockUserDefaultsStorage()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        defaults = nil
        super.tearDown()
    }

    func testCurrentFile_WithoutLink_CreatesTheLocalFileWithTheInitialContents() async throws {
        let localURL = fileURL("local")
        let sut = makeProvider(localURL: localURL)

        let (file, isShared) = try await sut.currentFile(initialContents: Data("empty".utf8)) {}

        XCTAssertFalse(isShared)
        XCTAssertEqual(file.url, localURL)
        XCTAssertEqual(try Data(contentsOf: localURL), Data("empty".utf8))
    }

    func testCurrentFile_ExistingLocalFile_IsNotOverwritten() async throws {
        let localURL = fileURL("local")
        try Data("data".utf8).write(to: localURL)
        let sut = makeProvider(localURL: localURL)

        _ = try await sut.currentFile(initialContents: Data("empty".utf8)) {}

        XCTAssertEqual(try Data(contentsOf: localURL), Data("data".utf8))
    }

    func testCurrentFile_LinkThatDoesNotResolve_FailsAndCreatesNothing() async {
        let localURL = fileURL("local")
        defaults.set(Data("not a bookmark".utf8), forKey: .iCloudSharingBookmark)
        let sut = makeProvider(localURL: localURL)

        do {
            _ = try await sut.currentFile(initialContents: Data("empty".utf8)) {}
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .sharedFileUnreachable)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: localURL.path))
        XCTAssertTrue(sut.hasLink)
    }

    func testCurrentFile_WithLink_IsTheSharedFile() async throws {
        let sharedURL = fileURL("shared")
        try Data("shared".utf8).write(to: sharedURL)
        let localURL = fileURL("local")
        let sut = makeProvider(localURL: localURL)
        try sut.link(sharedURL)

        let (file, isShared) = try await sut.currentFile(initialContents: Data("empty".utf8)) {}

        XCTAssertTrue(isShared)
        XCTAssertEqual(file.url.standardizedFileURL.resolvingSymlinksInPath(), sharedURL.standardizedFileURL.resolvingSymlinksInPath())
        XCTAssertFalse(FileManager.default.fileExists(atPath: localURL.path), "the local file isn't created for a link")
    }

    func testExistingFile_Missing_ThrowsMissing() async {
        let sut = makeProvider(localURL: fileURL("local"))

        do {
            _ = try await sut.existingFile(at: fileURL("missing")) {}
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .missing)
        }
    }

    func testCreateLinkedFile_WritesTheContentsAndLinksIt() throws {
        let sut = makeProvider(localURL: fileURL("local"))

        let file = try sut.createLinkedFile(in: tempDirectory, fileName: "Family", contents: Data("space".utf8))

        XCTAssertEqual(file.url.lastPathComponent, "Family.\(AutomergeDocumentFileNaming.fileExtension)")
        XCTAssertEqual(try Data(contentsOf: file.url), Data("space".utf8))
        XCTAssertEqual(sut.linkedFileURL?.lastPathComponent, file.url.lastPathComponent)
    }

    func testUnlink_ForgetsTheLinkAndKeepsTheFile() throws {
        let sut = makeProvider(localURL: fileURL("local"))
        let file = try sut.createLinkedFile(in: tempDirectory, fileName: "Family", contents: Data("space".utf8))

        sut.unlink()

        XCTAssertFalse(sut.hasLink)
        XCTAssertNil(sut.linkedFileURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.url.path))
    }

    func testReplaceLocalFile_KeepingBackup_CopiesTheOldFileFirst() throws {
        let localURL = fileURL("local")
        try Data("old".utf8).write(to: localURL)
        let sut = makeProvider(localURL: localURL)

        _ = try sut.replaceLocalFile(with: Data("new".utf8), keepingBackup: true)

        XCTAssertEqual(try Data(contentsOf: localURL), Data("new".utf8))
        XCTAssertEqual(try Data(contentsOf: fileURL("local.backup")), Data("old".utf8))
    }

    func testReplaceLocalFile_WithoutBackup_KeepsNoCopy() throws {
        let localURL = fileURL("local")
        try Data("old".utf8).write(to: localURL)
        let sut = makeProvider(localURL: localURL)

        _ = try sut.replaceLocalFile(with: Data("new".utf8), keepingBackup: false)

        XCTAssertEqual(try Data(contentsOf: localURL), Data("new".utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL("local.backup").path))
    }

    func testRestoreLocalFile_PutsBackTheBytesOrRemovesTheFile() throws {
        let localURL = fileURL("local")
        try Data("old".utf8).write(to: localURL)
        let sut = makeProvider(localURL: localURL)
        let previous = sut.localFileContents()
        _ = try sut.replaceLocalFile(with: Data("new".utf8), keepingBackup: false)

        sut.restoreLocalFile(previous)
        XCTAssertEqual(try Data(contentsOf: localURL), Data("old".utf8))

        sut.restoreLocalFile(nil)
        XCTAssertFalse(FileManager.default.fileExists(atPath: localURL.path))
    }

    func testLocalFileContents_NoFile_IsNil() {
        let sut = makeProvider(localURL: fileURL("local"))

        XCTAssertNil(sut.localFileContents())
    }
}

// MARK: - Private Methods

private extension AppleSpaceFileProviderTests {
    func fileURL(_ name: String) -> URL {
        tempDirectory.appendingPathComponent("\(name).\(AutomergeDocumentFileNaming.fileExtension)")
    }

    /// A provider whose local file is `localURL` and that still follows the link.
    func makeProvider(localURL: URL) -> AppleSpaceFileProvider {
        AppleSpaceFileProvider(
            fileURLOverride: nil,
            bookmarks: BookmarkStore(userDefaultsStorage: defaults),
            documentFileManager: FixedLocalFileManager(localURL: localURL)
        )
    }
}

/// Puts the default local file in the test's temporary directory.
private struct FixedLocalFileManager: DocumentFileManaging {
    let localURL: URL
    private let real = DocumentFileManager()

    func defaultLocalFileURL() -> URL { localURL }
    func ensureFileExists(at url: URL, initialData: Data) { real.ensureFileExists(at: url, initialData: initialData) }
    func replaceKeepingBackup(at url: URL, with data: Data) throws { try real.replaceKeepingBackup(at: url, with: data) }
    func writeTemporaryDocumentCopy(data: Data) throws -> URL { try real.writeTemporaryDocumentCopy(data: data) }
    func writeNewDocument(name: String, data: Data) throws -> URL { try real.writeNewDocument(name: name, data: data) }
}
