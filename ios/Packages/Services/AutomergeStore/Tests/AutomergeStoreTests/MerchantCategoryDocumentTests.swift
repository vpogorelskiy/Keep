import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import StorageApi
import XCTest

/// Merchant categories in the document: the `value` group, convergence of the same
/// merchant learned on two devices, delete and relearn, and the root map that older documents get
/// on open (and two devices may create offline).
final class MerchantCategoryDocumentTests: XCTestCase {
    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }

    // MARK: - Layout

    func testWrite_StoresValueGroup_AndReadsBack() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let lidl = try mapping("Lidl", category: "groceries")

        try writer.write(lidl, collection: collection, id: lidl.id, into: document)

        let entity = try entityMap(lidl.id, in: document)
        XCTAssertEqual(Set(document.keys(obj: entity)), ["id", "value"])
        let value = try childMap("value", of: entity, in: document)
        XCTAssertEqual(Set(document.keys(obj: value)), ["merchant", "categoryId"])
        XCTAssertEqual(try document.get(obj: value, key: "merchant"), .Scalar(.String("Lidl")))
        XCTAssertEqual(try document.get(obj: value, key: "categoryId"), .Scalar(.String("groceries")))
        XCTAssertEqual(try read(from: document), [lidl])
    }

    // MARK: - Two devices

    /// AC #5: both devices learn "Lidl" offline under the same deterministic id; after the merge each
    /// has one mapping, the same one, with spelling and category from one device.
    func testSameMerchantLearnedOfflineOnTwoDevices_ConvergesOnOneMapping() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let deviceA = base.fork()
        let deviceB = base.fork()
        let onA = try mapping("Lidl", category: "groceries")
        let onB = try mapping("LIDL ", category: "food")
        XCTAssertEqual(onA.id, onB.id)
        try writer.write(onA, collection: collection, id: onA.id, into: deviceA)
        try writer.write(onB, collection: collection, id: onB.id, into: deviceB)

        try deviceA.merge(other: deviceB)
        try deviceB.merge(other: deviceA)

        let mergedOnA = try read(from: deviceA)
        XCTAssertEqual(mergedOnA.count, 1)
        XCTAssertTrue([onA, onB].contains(mergedOnA[0]), "one device's whole mapping: \(mergedOnA)")
        XCTAssertEqual(try read(from: deviceB), mergedOnA, "both devices agree")
    }

    func testRootMapsCreatedOnTwoDevices_SameMerchantOnBoth_OneMappingFromTheVisibleMap() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let onA = try mapping("Lidl", category: "groceries")
        let onB = try mapping("Lidl", category: "food")
        try writer.write(onA, collection: collection, id: onA.id, into: deviceA)
        try writer.write(onB, collection: collection, id: onB.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(try deviceA.getAll(obj: .ROOT, key: collection).count, 2, "the setup must produce a conflict")
        let visibleOnly = try LegacyAutomergeEntityReader()
            .read(MerchantCategory.self, collection: collection, from: deviceA)
            .map { try $0.result.get() }
        XCTAssertEqual(visibleOnly.count, 1)
        XCTAssertEqual(try read(from: deviceA), visibleOnly, "one mapping per merchant, from the visible map")
    }

    func testRootMapsCreatedOnTwoDevices_DifferentMerchants_BothVisible() throws {
        let (deviceA, deviceB) = try devicesThatEachCreatedTheRootMap()
        let fromA = try mapping("Lidl", category: "groceries")
        let fromB = try mapping("Pet Zone Sm", category: "pets")
        try writer.write(fromA, collection: collection, id: fromA.id, into: deviceA)
        try writer.write(fromB, collection: collection, id: fromB.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(Set(try read(from: deviceA)), [fromA, fromB])
    }

    func testMerge_MappingChange_IsReportedAsThatMapping() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let lidl = try mapping("Lidl", category: "groceries")
        try writer.write(lidl, collection: collection, id: lidl.id, into: base)
        let receiver = base.fork()
        let sender = base.fork()
        var changed = lidl
        changed.categoryId = "food"
        try writer.write(changed, collection: collection, id: lidl.id, into: sender)

        let patches = try receiver.mergeWithPatches(other: sender)

        XCTAssertEqual(
            DocumentChangeExtractor.changes(from: patches, in: receiver),
            .entities([.merchantCategory: [lidl.id]])
        )
    }

    // MARK: - Delete, then relearn

    func testDeleteThenRestoreDeleted_LetsTheMerchantBeLearnedAgain() async throws {
        let sut = makeStore(at: tempDirectory.appendingPathComponent("a.\(AutomergeDocumentFileNaming.fileExtension)"))
        try await sut.configure()
        let lidl = try mapping("Lidl", category: "groceries")
        try await sut.save(lidl, id: lidl.id)
        try await sut.deleteBatch(ids: [lidl.id], type: MerchantCategory.self)

        try await sut.save(lidl, id: lidl.id)
        let ignored: [MerchantCategory] = try await sut.fetchAll(type: MerchantCategory.self)
        XCTAssertEqual(ignored, [], "a write to a deleted mapping is dropped")
        let isDeleted = try await sut.isDeleted(collection: .merchantCategory, id: lidl.id)
        XCTAssertTrue(isDeleted)

        try await sut.restoreDeleted(ids: [lidl.id], type: MerchantCategory.self)
        try await sut.save(lidl, id: lidl.id)

        let relearned: [MerchantCategory] = try await sut.fetchAll(type: MerchantCategory.self)
        XCTAssertEqual(relearned, [lidl])
    }

    // MARK: - Private Variables

    private let writer = AutomergeDiffWriter()
    private let reader = AutomergeEntityReader()
    private let collection = DocumentCollection.merchantCategory.rawValue
    private var tempDirectory: URL!

}

// MARK: - Private Methods

private extension MerchantCategoryDocumentTests {
    func mapping(
        _ merchant: String,
        category: String
    ) throws -> MerchantCategory {
        try XCTUnwrap(MerchantCategory(merchant: merchant, categoryId: category))
    }

    func makeStore(at url: URL) -> AutomergeStoreImpl {
        AutomergeStoreImpl(
            fileURLOverride: url,
            bookmarkStore: BookmarkStore(userDefaultsStorage: MockUserDefaultsStorage())
        )
    }

    func read(from document: Document) throws -> [MerchantCategory] {
        try reader.read(MerchantCategory.self, collection: collection, from: document).map { try $0.result.get() }
    }

    func entityMap(_ id: String, in document: Document) throws -> ObjId {
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: collection),
              case .Object(let entityId, .Map) = try document.get(obj: collectionId, key: id) else {
            XCTFail("entity \(id) missing")
            throw CocoaError(.coderValueNotFound)
        }
        return entityId
    }

    func childMap(_ key: String, of parent: ObjId, in document: Document) throws -> ObjId {
        guard case .Object(let child, .Map) = try document.get(obj: parent, key: key) else {
            XCTFail("\(key) isn't a map")
            throw CocoaError(.coderValueNotFound)
        }
        return child
    }

    /// A document from before merchant categories (no `MerchantCategory` map), opened offline on two
    /// devices: each creates the map (`ensureCollections`).
    func devicesThatEachCreatedTheRootMap() throws -> (Document, Document) {
        let base = DocumentSchema.makeEmptyDocument()
        try base.delete(obj: .ROOT, key: collection)
        let deviceA = base.fork()
        let deviceB = base.fork()
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceA))
        XCTAssertTrue(try DocumentSchema.ensureCollections(in: deviceB))
        return (deviceA, deviceB)
    }
}
