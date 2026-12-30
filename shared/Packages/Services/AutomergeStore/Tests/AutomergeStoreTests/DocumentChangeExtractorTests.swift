import Automerge
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

final class DocumentChangeExtractorTests: XCTestCase {
    let writer = AutomergeDiffWriter()
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    func testMerge_ReportsCreatedEditedAndDeletedEntities() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let kept = makeTransaction(id: "kept")
        let removed = makeTransaction(id: "removed")
        try writer.write(kept, collection: DocumentCollection.transaction.rawValue, id: kept.id, into: base)
        try writer.write(removed, collection: DocumentCollection.transaction.rawValue, id: removed.id, into: base)
        let receiver = base.fork()
        let sender = base.fork()

        var edited = kept
        edited.notes = "edited"
        try writer.write(edited, collection: DocumentCollection.transaction.rawValue, id: edited.id, into: sender)
        let created = makeTransaction(id: "created")
        try writer.write(created, collection: DocumentCollection.transaction.rawValue, id: created.id, into: sender)
        try Tombstones.markDeleted(collection: DocumentCollection.transaction.rawValue, id: removed.id, in: sender)
        try deleteEntity(collection: DocumentCollection.transaction.rawValue, id: removed.id, in: sender)
        let account = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD")
        try writer.write(account, collection: DocumentCollection.account.rawValue, id: account.id, into: sender)

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(
            DocumentChangeExtractor.changes(from: patches),
            .entities([.transaction: ["kept", "created", "removed"], .account: ["cash"]])
        )
    }

    func testMerge_GroupAndTagChanges_ReportTheEntity() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let original = makeTransaction(id: "t1", tags: ["food"])
        try writer.write(original, collection: DocumentCollection.transaction.rawValue, id: original.id, into: base)
        let receiver = base.fork()
        let sender = base.fork()

        var edited = original
        edited.fromAmount = 42
        edited.tags = ["food", "work"]
        try writer.write(edited, collection: DocumentCollection.transaction.rawValue, id: edited.id, into: sender)

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(DocumentChangeExtractor.changes(from: patches), .entities([.transaction: ["t1"]]))
    }

    func testDifference_MatchesMergePatches() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let receiver = base.fork()
        let sender = base.fork()
        let created = makeTransaction(id: "t1")
        try writer.write(created, collection: DocumentCollection.transaction.rawValue, id: created.id, into: sender)
        let headsBefore = receiver.heads()

        try receiver.merge(other: sender)

        let patches = receiver.difference(from: headsBefore, to: receiver.heads())
        XCTAssertEqual(DocumentChangeExtractor.changes(from: patches), .entities([.transaction: ["t1"]]))
    }

    func testRootLevelChange_ReportsAll() throws {
        let receiver = DocumentSchema.makeEmptyDocument()
        let sender = receiver.fork()
        try sender.put(obj: .ROOT, key: "Unknown", value: .String("x"))

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(DocumentChangeExtractor.changes(from: patches), .all)
    }

    func testRetiredProjectCollection_IsIgnored() throws {
        // A document from before projects were removed (ADR 0047): an older build creates the map,
        // writes into it and tombstones an entry; none of it touches the local store.
        let receiver = DocumentSchema.makeEmptyDocument()
        let sender = receiver.fork()
        let projects = try sender.putObject(obj: .ROOT, key: "Project", ty: .Map)
        let trip = try sender.putObject(obj: projects, key: "trip", ty: .Map)
        try sender.put(obj: trip, key: "name", value: .String("Trip"))
        try Tombstones.markDeleted(collection: "Project", id: "old", in: sender)
        let transaction = makeTransaction(id: "t1")
        try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: sender)

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(DocumentChangeExtractor.changes(from: patches), .entities([.transaction: ["t1"]]))
    }

    func testNoPatches_ReportsNoEntities() {
        XCTAssertEqual(DocumentChangeExtractor.changes(from: []), .entities([:]))
    }
}

// MARK: - Helpers

private extension DocumentChangeExtractorTests {
    func makeTransaction(id: String, tags: [String] = []) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            date: date,
            tags: tags,
            createdAt: date,
            updatedAt: date
        )
    }

    func deleteEntity(collection: String, id: String, in document: Document) throws {
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: collection) else { return }
        try document.delete(obj: collectionId, key: id)
    }
}
