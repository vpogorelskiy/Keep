import Automerge
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

/// Documents from before projects were removed (ADR 0047) still open: the `Project` root map, its
/// tombstones and a transaction's `projectId` are ignored, and saving a transaction drops the key.
final class LegacyProjectDataTests: XCTestCase {
    // MARK: - Public Variables

    let writer = AutomergeDiffWriter()
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    // MARK: - Public Methods

    func testNewDocument_HasNoProjectMap() throws {
        let document = DocumentSchema.makeEmptyDocument()

        XCTAssertNil(try document.get(obj: .ROOT, key: Constants.projectKey))
    }

    func testLegacyDocument_TransactionLoads() throws {
        let document = try makeLegacyDocument()

        let results = try AutomergeEntityReader().read(
            Transaction.self,
            collection: DocumentCollection.transaction.rawValue,
            from: document
        )

        XCTAssertEqual(results.map(\.id), ["t1"])
        XCTAssertEqual(try results.first?.result.get().notes, "Taxi")
    }

    func testSavingALegacyTransaction_RemovesProjectIdAndLeavesTheProjectMap() throws {
        let document = try makeLegacyDocument()
        var transaction = makeTransaction()
        transaction.notes = "Taxi home"

        try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)

        let entity = try entityMap(DocumentCollection.transaction.rawValue, id: transaction.id, in: document)
        XCTAssertNil(try document.get(obj: entity, key: Constants.projectIdKey))
        XCTAssertEqual(try document.get(obj: entity, key: "notes"), .Scalar(.String("Taxi home")))
        XCTAssertNoThrow(try entityMap(Constants.projectKey, id: "trip", in: document))
    }

    func testEnsureCollections_LeavesALegacyDocumentsProjectMap() throws {
        let document = try makeLegacyDocument()

        try DocumentSchema.ensureCollections(in: document)

        XCTAssertNoThrow(try entityMap(Constants.projectKey, id: "trip", in: document))
    }

    // MARK: - Constants

    private enum Constants {
        static let projectKey = "Project"
        static let projectIdKey = "projectId"
    }
}

// MARK: - Private Methods

private extension LegacyProjectDataTests {
    /// A document as a build with projects wrote it: a `Project` map with an entry, a project
    /// tombstone, and a transaction that references the project.
    func makeLegacyDocument() throws -> Document {
        let document = DocumentSchema.makeEmptyDocument()
        let projects = try document.putObject(obj: .ROOT, key: "Project", ty: .Map)
        let trip = try document.putObject(obj: projects, key: "trip", ty: .Map)
        try document.put(obj: trip, key: "id", value: .String("trip"))
        try document.put(obj: trip, key: "name", value: .String("Trip"))
        try Tombstones.markDeleted(collection: "Project", id: "old", in: document)

        let transaction = makeTransaction()
        try writer.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)
        let entity = try entityMap(DocumentCollection.transaction.rawValue, id: transaction.id, in: document)
        try document.put(obj: entity, key: "projectId", value: .String("trip"))
        return document
    }

    func makeTransaction() -> Transaction {
        Transaction(
            id: "t1",
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            notes: "Taxi",
            date: date,
            createdAt: date,
            updatedAt: date
        )
    }

    func entityMap(_ collection: String, id: String, in document: Document) throws -> ObjId {
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: collection),
              case .Object(let entityId, .Map) = try document.get(obj: collectionId, key: id) else {
            throw NotAMap(path: "\(collection)/\(id)")
        }
        return entityId
    }
}

/// A collection or entity in the test document isn't the map the test expects.
private struct NotAMap: Error {
    let path: String
}
