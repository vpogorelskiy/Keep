import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import StorageApi
import TestSupport
import XCTest

final class TombstonesTests: XCTestCase {
    var tempDirectory: URL!
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }

    @MainActor
    func testEditOnOneDevice_DeleteOnOther_DeleteWinsAndLaterSavesAreIgnored() async throws {
        let urlA = tempDirectory.appendingPathComponent("a.\(AutomergeDocumentFileNaming.fileExtension)")
        let urlB = tempDirectory.appendingPathComponent("b.\(AutomergeDocumentFileNaming.fileExtension)")
        let deviceA = makeStore(at: urlA)
        try await deviceA.configure()
        let original = makeTransaction(notes: "lunch")
        try await deviceA.save(original, id: original.id)
        try await deviceA.syncNow()
        try FileManager.default.copyItem(at: urlA, to: urlB)

        let deviceB = makeStore(at: urlB)
        try await deviceB.configure()
        try await deviceB.delete(id: original.id, type: Transaction.self)

        var edited = original
        edited.notes = "dinner"
        try await deviceA.save(edited, id: original.id)
        try await deviceA._test_simulateExternalChange(from: urlB)

        let afterMerge: Transaction? = try await deviceA.fetch(id: original.id)
        XCTAssertNil(afterMerge)

        // A rejected write asks observers to reload.
        let reload = StreamRecorder(deviceA.externalChanges())
        defer { reload.stop() }
        edited.notes = "late edit"
        try await deviceA.save(edited, id: original.id)
        await waitUntil { reload.values == [.entities([.transaction: [original.id]])] }
        // Asserting that no second change follows: let the reader take what is still buffered.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(reload.values, [.entities([.transaction: [original.id]])])

        let afterResave: Transaction? = try await deviceA.fetch(id: original.id)
        XCTAssertNil(afterResave)
        let all = try await deviceA.fetchAll(type: Transaction.self)
        XCTAssertTrue(all.isEmpty)
    }

    func testReader_SkipsEntityRecreatedConcurrentlyWithDelete() throws {
        let writer = AutomergeDiffWriter()
        let base = DocumentSchema.makeEmptyDocument()
        let original = makeTransaction()
        try writer.write(original, collection: DocumentCollection.transaction.rawValue, id: original.id, into: base)

        // Device B deletes; device A, unaware, removes and recreates the entity map at the same id.
        let deviceA = base.fork()
        let deviceB = base.fork()
        try Tombstones.markDeleted(collection: DocumentCollection.transaction.rawValue, id: original.id, in: deviceB)
        try deleteEntity(original.id, in: deviceB)
        try deleteEntity(original.id, in: deviceA)
        try writer.write(original, collection: DocumentCollection.transaction.rawValue, id: original.id, into: deviceA)

        try deviceA.merge(other: deviceB)

        let read = try AutomergeEntityReader().read(Transaction.self, collection: DocumentCollection.transaction.rawValue, from: deviceA)
        XCTAssertTrue(read.isEmpty)
    }

    func testDeleteBatch_RemovesAndTombstonesEveryId() async throws {
        let url = tempDirectory.appendingPathComponent("a.\(AutomergeDocumentFileNaming.fileExtension)")
        let sut = makeStore(at: url)
        try await sut.configure()
        for id in ["t1", "t2", "t3"] {
            var transaction = makeTransaction()
            transaction = Transaction(
                id: id,
                type: transaction.type,
                fromAmount: transaction.fromAmount,
                fromAccountId: transaction.fromAccountId,
                date: date,
                createdAt: date,
                updatedAt: date
            )
            try await sut.save(transaction, id: id)
        }

        try await sut.deleteBatch(ids: ["t1", "t2"], type: Transaction.self)

        let remaining = try await sut.fetchAll(type: Transaction.self)
        XCTAssertEqual(remaining.map(\.id), ["t3"])
        let reloaded = try Document(Data(contentsOf: url))
        XCTAssertEqual(try Tombstones.deletedIds(collection: DocumentCollection.transaction.rawValue, in: reloaded), ["t1", "t2"])
    }

    @MainActor
    func testSaveBatch_RejectedIds_PublishOneChange() async throws {
        let url = tempDirectory.appendingPathComponent("a.\(AutomergeDocumentFileNaming.fileExtension)")
        let sut = makeStore(at: url)
        try await sut.configure()
        let transactions = ["t1", "t2", "t3"].map { makeTransaction(id: $0) }
        for transaction in transactions {
            try await sut.save(transaction, id: transaction.id)
        }
        try await sut.deleteBatch(ids: ["t1", "t2"], type: Transaction.self)

        let published = StreamRecorder(sut.externalChanges())
        defer { published.stop() }
        for try await _ in sut.saveBatch(transactions.map { (entity: $0, id: $0.id) }) {}

        await waitUntil { published.values == [.entities([.transaction: ["t1", "t2"]])] }
        // Asserting that no second change follows: let the reader take what is still buffered.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(published.values, [.entities([.transaction: ["t1", "t2"]])])
    }

    func testRestoreDeleted_AllowsSavingTheIdAgain_AndKeepsOtherTombstones() async throws {
        let url = tempDirectory.appendingPathComponent("a.\(AutomergeDocumentFileNaming.fileExtension)")
        let sut = makeStore(at: url)
        try await sut.configure()
        let account = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD")
        let transaction = makeTransaction(id: "t1")
        try await sut.save(account, id: account.id)
        try await sut.save(transaction, id: transaction.id)
        try await sut.delete(id: account.id, type: Account.self)
        try await sut.delete(id: transaction.id, type: Transaction.self)

        try await sut.restoreDeleted(ids: [account.id], type: Account.self)
        try await sut.save(account, id: account.id)
        try await sut.save(transaction, id: transaction.id)

        let restored: Account? = try await sut.fetch(id: account.id)
        let stillDeleted: Transaction? = try await sut.fetch(id: transaction.id)
        XCTAssertEqual(restored?.id, account.id)
        XCTAssertNil(stillDeleted)
    }

    func testUnmarkDeleted_RemovesTheIdFromEveryConflictingMap() throws {
        let base = Document()
        let deviceA = base.fork()
        let deviceB = base.fork()
        try Tombstones.markDeleted(collection: DocumentCollection.account.rawValue, id: "cash", in: deviceA)
        try Tombstones.markDeleted(collection: DocumentCollection.account.rawValue, id: "cash", in: deviceB)
        try deviceA.merge(other: deviceB)

        XCTAssertTrue(try Tombstones.unmarkDeleted(collection: DocumentCollection.account.rawValue, ids: ["cash"], in: deviceA))

        XCTAssertFalse(try Tombstones.isDeleted(collection: DocumentCollection.account.rawValue, id: "cash", in: deviceA))
    }

    func testTombstones_TrackIdsPerCollection() throws {
        let document = DocumentSchema.makeEmptyDocument()

        try Tombstones.markDeleted(collection: DocumentCollection.transaction.rawValue, id: "t1", in: document)
        try Tombstones.markDeleted(collection: DocumentCollection.account.rawValue, id: "a1", in: document)

        XCTAssertTrue(try Tombstones.isDeleted(collection: DocumentCollection.transaction.rawValue, id: "t1", in: document))
        XCTAssertFalse(try Tombstones.isDeleted(collection: DocumentCollection.account.rawValue, id: "t1", in: document))
        XCTAssertEqual(try Tombstones.deletedIds(collection: DocumentCollection.transaction.rawValue, in: document), ["t1"])
    }

    func testMapsCreatedOnBothDevices_KeepEveryTombstoneAfterMerge() throws {
        // A document from before tombstones: neither device has the map yet.
        let base = Document()
        let deviceA = base.fork()
        let deviceB = base.fork()
        try Tombstones.markDeleted(collection: DocumentCollection.transaction.rawValue, id: "from-a", in: deviceA)
        try Tombstones.markDeleted(collection: DocumentCollection.transaction.rawValue, id: "from-b", in: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(try Tombstones.deletedIds(collection: DocumentCollection.transaction.rawValue, in: deviceA), ["from-a", "from-b"])
        XCTAssertTrue(try Tombstones.isDeleted(collection: DocumentCollection.transaction.rawValue, id: "from-a", in: deviceA))
        XCTAssertTrue(try Tombstones.isDeleted(collection: DocumentCollection.transaction.rawValue, id: "from-b", in: deviceA))
    }
}

// MARK: - Helpers

private extension TombstonesTests {
    func makeStore(at url: URL) -> AutomergeStoreImpl {
        AutomergeStoreImpl.makeForTesting(fileProvider: PlainFileSpaceFileProvider(localFileURL: url))
    }

    func makeTransaction(notes: String? = nil) -> Transaction {
        Transaction(
            id: "tx-1",
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            notes: notes,
            date: date,
            createdAt: date,
            updatedAt: date
        )
    }

    func makeTransaction(id: String) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            date: date,
            createdAt: date,
            updatedAt: date
        )
    }

    func deleteEntity(_ id: String, in document: Document) throws {
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: DocumentCollection.transaction.rawValue) else { return }
        try document.delete(obj: collectionId, key: id)
    }
}
