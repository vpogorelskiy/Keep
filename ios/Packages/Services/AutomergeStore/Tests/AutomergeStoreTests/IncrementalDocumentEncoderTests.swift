import Automerge
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

final class IncrementalDocumentEncoderTests: XCTestCase {
    let writer = AutomergeDiffWriter()
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    func testLocalEdit_AppendsOnlyTheNewChange() throws {
        let (document, data) = try loadedDocument(transactionCount: 500)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: data)

        try writer.write(makeTransaction(id: "new"), collection: DocumentCollection.transaction.rawValue, id: "new", into: document)
        let contents = sut.contents()

        XCTAssertEqual(sut.appendedChunkCount, 1)
        XCTAssertLessThan(contents.count - data.count, 2_048, "only the new change is appended")
        try assertLoads(contents, to: document)
    }

    func testNoChanges_ReturnsPreviousContents() throws {
        let (document, data) = try loadedDocument(transactionCount: 10)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: data)

        XCTAssertEqual(sut.contents(), data)
        XCTAssertEqual(sut.appendedChunkCount, 0)
    }

    func testMergedChanges_AreAppendedToo() throws {
        let (document, data) = try loadedDocument(transactionCount: 10)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: data)
        let other = try Document(data)
        try writer.write(makeTransaction(id: "remote"), collection: DocumentCollection.transaction.rawValue, id: "remote", into: other)

        try document.merge(other: other)
        try writer.write(makeTransaction(id: "local"), collection: DocumentCollection.transaction.rawValue, id: "local", into: document)

        try assertLoads(sut.contents(), to: document)
    }

    func testOtherFullSaveOfTheDocument_DoesNotDropChanges() throws {
        let (document, data) = try loadedDocument(transactionCount: 10)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: data)
        try writer.write(makeTransaction(id: "before-copy"), collection: DocumentCollection.transaction.rawValue, id: "before-copy", into: document)

        _ = document.save() // e.g. writing a copy for sharing
        try writer.write(makeTransaction(id: "after-copy"), collection: DocumentCollection.transaction.rawValue, id: "after-copy", into: document)

        try assertLoads(sut.contents(), to: document)
    }

    func testRepeatedSaves_EachLoadToTheCurrentDocument() throws {
        let (document, data) = try loadedDocument(transactionCount: 10)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: data)

        for index in 0..<5 {
            try writer.write(makeTransaction(id: "t\(index)"), collection: DocumentCollection.transaction.rawValue, id: "t\(index)", into: document)
            try assertLoads(sut.contents(), to: document)
        }
        XCTAssertEqual(sut.appendedChunkCount, 5)
    }

    func testRequestedCompaction_WritesFullSave() throws {
        let (document, data) = try loadedDocument(transactionCount: 10)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: data)
        try writer.write(makeTransaction(id: "a"), collection: DocumentCollection.transaction.rawValue, id: "a", into: document)
        _ = sut.contents()

        sut.requestCompaction()
        try writer.write(makeTransaction(id: "b"), collection: DocumentCollection.transaction.rawValue, id: "b", into: document)
        let compacted = sut.contents()

        XCTAssertEqual(sut.appendedChunkCount, 0)
        try assertLoads(compacted, to: document)

        try writer.write(makeTransaction(id: "c"), collection: DocumentCollection.transaction.rawValue, id: "c", into: document)
        let next = sut.contents()
        XCTAssertEqual(sut.appendedChunkCount, 1)
        XCTAssertLessThan(next.count - compacted.count, 2_048, "a full save resets what counts as new")
        try assertLoads(next, to: document)
    }

    func testUnknownPersistedData_FirstWriteIsFullSave() throws {
        let document = DocumentSchema.makeEmptyDocument()
        try writer.write(makeTransaction(id: "a"), collection: DocumentCollection.transaction.rawValue, id: "a", into: document)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: nil)

        try assertLoads(sut.contents(), to: document)
        XCTAssertEqual(sut.appendedChunkCount, 0)
    }

    func testTooManyChunks_Compacts() throws {
        let (document, data) = try loadedDocument(transactionCount: 1)
        let sut = IncrementalDocumentEncoder(document: document, persistedData: data)

        for index in 0..<101 {
            var transaction = makeTransaction(id: "edited")
            transaction.fromAmount = Amount(Decimal(index))
            try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)
            _ = sut.contents()
        }

        XCTAssertLessThan(sut.appendedChunkCount, 100)
        try assertLoads(sut.contents(), to: document)
    }
}

// MARK: - Helpers

private extension IncrementalDocumentEncoderTests {
    /// A document as `KeepDocument` holds it after opening a file: loaded from saved bytes.
    func loadedDocument(transactionCount: Int) throws -> (Document, Data) {
        let source = DocumentSchema.makeEmptyDocument()
        for index in 0..<transactionCount {
            let transaction = makeTransaction(id: "seed-\(index)")
            try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: source)
        }
        let data = source.save()
        return (try Document(data), data)
    }

    func assertLoads(_ data: Data, to document: Document, file: StaticString = #filePath, line: UInt = #line) throws {
        let loaded = try Document(data)
        XCTAssertEqual(loaded.heads(), document.heads(), "written bytes hold every change", file: file, line: line)
    }

    func makeTransaction(id: String) -> Transaction {
        Transaction(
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
