import Automerge
@testable import AutomergeStore
import StorageApi
import XCTest

/// Whether a file's bytes are a space document this version can read (the check the storage
/// provider's file inspector uses), and the document format version.
final class SpaceFileContentTests: XCTestCase {
    // MARK: - Content

    func testContent_NewDocument_IsReadableAndCarriesTheCurrentVersion() throws {
        let document = DocumentSchema.makeEmptyDocument()

        XCTAssertEqual(DocumentSchema.formatVersion(of: document), DocumentSchema.currentFormatVersion)
        XCTAssertEqual(AutomergeStoreImpl.spaceFileContent(of: try document.save()), .readable)
    }

    func testContent_DocumentWithoutVersion_IsVersionOne() throws {
        let document = Document()

        XCTAssertEqual(DocumentSchema.formatVersion(of: document), 1)
        XCTAssertEqual(AutomergeStoreImpl.spaceFileContent(of: try document.save()), .readable)
    }

    func testContent_NewerVersion_IsNewerFormat() throws {
        let document = DocumentSchema.makeEmptyDocument()
        try document.put(obj: .ROOT, key: DocumentSchema.formatVersionKey, value: .Int(DocumentSchema.currentFormatVersion + 1))

        XCTAssertEqual(AutomergeStoreImpl.spaceFileContent(of: try document.save()), .newerFormat)
    }

    func testContent_NotADocument_IsUnreadable() {
        XCTAssertEqual(AutomergeStoreImpl.spaceFileContent(of: Data("not a space".utf8)), .unreadable)
    }

    func testContent_EmptyFile_IsUnreadable() {
        XCTAssertEqual(AutomergeStoreImpl.spaceFileContent(of: Data()), .unreadable)
    }

    func testFormatVersionChange_IsNotReportedAsAChangedDocument() throws {
        let base = Document()
        let receiver = base.fork()
        let sender = base.fork()
        try sender.put(obj: .ROOT, key: DocumentSchema.formatVersionKey, value: .Int(1))

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(DocumentChangeExtractor.changes(from: patches), .entities([:]))
    }
}
