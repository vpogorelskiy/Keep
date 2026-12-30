import Automerge
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

/// `docs/contracts/sync-document.md` as tests: a document built from the contract's raw layout, the way
/// another platform would write it, reads back; and what this writer stores has that layout. Built with
/// Automerge calls only, so they port to the Android app.
final class SyncDocumentContractTests: XCTestCase {
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    func testReader_DecodesADocumentInTheContractLayout() throws {
        let document = Document()
        try document.put(obj: .ROOT, key: "formatVersion", value: .Int(1))
        let transactions = try document.putObject(obj: .ROOT, key: "Transaction", ty: .Map)
        let lunch = try document.putObject(obj: transactions, key: "t-lunch", ty: .Map)
        try document.put(obj: lunch, key: "id", value: .String("t-lunch"))
        let routing = try document.putObject(obj: lunch, key: "routing", ty: .Map)
        try document.put(obj: routing, key: "type", value: .String("expense"))
        try document.put(obj: routing, key: "fromAmount", value: .Int(125_000))
        try document.put(obj: routing, key: "toAmount", value: .Int(0))
        try document.put(obj: routing, key: "fromAccountId", value: .String("cash"))
        try document.put(obj: routing, key: "toAccountId", value: .String(""))
        let tags = try document.putObject(obj: lunch, key: "tags", ty: .Map)
        try document.put(obj: tags, key: "food", value: .Boolean(true))
        try document.put(obj: tags, key: "work", value: .Boolean(true))
        try document.put(obj: lunch, key: "notes", value: .String("lunch"))
        try document.put(obj: lunch, key: "date", value: .Timestamp(date))
        try document.put(obj: lunch, key: "isDraft", value: .Boolean(false))
        try document.put(obj: lunch, key: "createdAt", value: .Timestamp(date))
        try document.put(obj: lunch, key: "updatedAt", value: .Timestamp(date))
        try document.put(obj: lunch, key: "groupId", value: .String("g-lunch"))
        try document.put(obj: lunch, key: "projectId", value: .String("retired"))
        let legacyChildren = try document.putObject(obj: lunch, key: "childrenIds", ty: .List)
        try document.insert(obj: legacyChildren, index: 0, value: .String("t-old-part"))
        let deleted = try document.putObject(obj: transactions, key: "t-deleted", ty: .Map)
        try document.put(obj: deleted, key: "id", value: .String("t-deleted"))
        let tombstones = try document.putObject(obj: .ROOT, key: "Tombstones", ty: .Map)
        try document.put(obj: tombstones, key: "Transaction/t-deleted", value: .Timestamp(date))
        try document.put(obj: .ROOT, key: "Favorite", value: .String("unknown root keys are ignored"))

        let read = try AutomergeEntityReader().read(Transaction.self, collection: "Transaction", from: document)

        XCTAssertEqual(read.map(\.id), ["t-lunch"], "tombstoned ids are skipped")
        let transaction = try XCTUnwrap(read.first).result.get()
        XCTAssertEqual(transaction.type, .expense)
        XCTAssertEqual(transaction.fromAmount, 12.5)
        XCTAssertEqual(transaction.fromAccountId, "cash")
        XCTAssertEqual(transaction.tags, ["food", "work"])
        XCTAssertEqual(transaction.notes, "lunch")
        XCTAssertEqual(transaction.date, date)
        XCTAssertEqual(transaction.groupId, "g-lunch")
        XCTAssertEqual(DocumentSchema.formatVersion(of: document), 1)
    }

    func testFormatVersion_MissingKeyReadsAsVersionOne() {
        XCTAssertEqual(DocumentSchema.formatVersion(of: Document()), 1)
    }

    func testNewDocument_HasTheContractRootKeys() throws {
        let document = DocumentSchema.makeEmptyDocument()

        XCTAssertEqual(
            document.keys(obj: .ROOT).sorted(),
            ["Account", "BudgetLine", "MerchantCategory", "RecurringRule", "SpendingCategory", "Tombstones",
             "Transaction", "formatVersion"]
        )
        XCTAssertEqual(try document.get(obj: .ROOT, key: "formatVersion"), .Scalar(.Int(1)))
    }

    func testWriter_StoresTheContractLayout() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let transaction = Transaction(
            id: "t-lunch",
            type: .expense,
            fromAmount: 12.5,
            fromAccountId: "cash",
            notes: "lunch",
            date: date,
            tags: ["food", "work"],
            groupId: "g-lunch",
            createdAt: date,
            updatedAt: date
        )

        _ = try AutomergeDiffWriter().write(transaction, collection: "Transaction", id: transaction.id, into: document)
        try Tombstones.markDeleted(collection: "Transaction", id: "t-gone", in: document, at: date)

        let entity = try object(at: ["Transaction", "t-lunch"], in: document)
        let routing = try object(at: ["Transaction", "t-lunch", "routing"], in: document)
        XCTAssertEqual(try document.get(obj: routing, key: "type"), .Scalar(.String("expense")))
        XCTAssertEqual(try document.get(obj: routing, key: "fromAmount"), .Scalar(.Int(125_000)))
        XCTAssertEqual(try document.get(obj: routing, key: "fromAccountId"), .Scalar(.String("cash")))
        XCTAssertNil(try document.get(obj: entity, key: "fromAmount"), "grouped fields aren't stored at the top level")
        let tags = try object(at: ["Transaction", "t-lunch", "tags"], in: document)
        XCTAssertEqual(document.keys(obj: tags).sorted(), ["food", "work"])
        XCTAssertEqual(try document.get(obj: tags, key: "food"), .Scalar(.Boolean(true)))
        XCTAssertEqual(try document.get(obj: entity, key: "date"), .Scalar(.Timestamp(date)))
        XCTAssertEqual(try document.get(obj: entity, key: "groupId"), .Scalar(.String("g-lunch")))
        XCTAssertNil(try document.get(obj: entity, key: "childrenIds"), "a split is its parts, with no child list")
        let tombstones = try object(at: ["Tombstones"], in: document)
        XCTAssertEqual(try document.get(obj: tombstones, key: "Transaction/t-gone"), .Scalar(.Timestamp(date)))
    }
}

// MARK: - Private Methods

private extension SyncDocumentContractTests {
    /// The map at `path` of keys from the root.
    func object(
        at path: [String],
        in document: Document
    ) throws -> ObjId {
        var current = ObjId.ROOT
        for key in path {
            guard case .Object(let id, .Map) = try document.get(obj: current, key: key) else {
                throw MissingMap(path: path.joined(separator: "."))
            }
            current = id
        }
        return current
    }
}

/// The document has no map where the contract puts one.
private struct MissingMap: Error {
    let path: String
}
