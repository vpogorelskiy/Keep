import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import StorageApi
import XCTest

/// The platform-neutral document core: bytes in, merges, bytes out. No file system involved.
final class SpaceDocumentTests: XCTestCase {
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    func testApplyRemoteContents_ForksConverge() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let local = try SpaceDocument(contents: base.save())
        let remote = try SpaceDocument(contents: base.save())
        try write(makeTransaction(id: "local"), into: local.automerge)
        try write(makeTransaction(id: "remote"), into: remote.automerge)

        let merge = try local.applyRemoteContents(remote.contentsForWrite())
        _ = try remote.applyRemoteContents(local.contentsForWrite())

        XCTAssertEqual(merge, RemoteMerge(changes: .entities([.transaction: ["remote"]]), remoteLacksChanges: true))
        XCTAssertEqual(local.automerge.heads(), remote.automerge.heads())
        XCTAssertEqual(try transactionIds(in: local.automerge), ["local", "remote"])
    }

    func testApplyRemoteContents_NothingNew_ReportsNoChanges() throws {
        let document = try SpaceDocument(contents: DocumentSchema.makeEmptyDocument().save())
        try write(makeTransaction(id: "tx-1"), into: document.automerge)

        XCTAssertEqual(
            try document.applyRemoteContents(document.contentsForWrite()),
            RemoteMerge(changes: nil, remoteLacksChanges: false)
        )
    }

    func testApplyRemoteContents_RemoteIsBehind_SaysItLacksChanges() throws {
        let behind = DocumentSchema.makeEmptyDocument().save()
        let document = try SpaceDocument(contents: behind)
        try write(makeTransaction(id: "tx-1"), into: document.automerge)

        XCTAssertEqual(
            try document.applyRemoteContents(behind),
            RemoteMerge(changes: nil, remoteLacksChanges: true)
        )
    }

    func testInit_UnreadableBytes_ThrowsUnreadable() {
        XCTAssertThrowsError(try SpaceDocument(contents: Data("not automerge".utf8))) { error in
            guard case .unreadable = error as? DocumentOpenError else {
                return XCTFail("expected .unreadable, got \(error)")
            }
        }
        XCTAssertThrowsError(try SpaceDocument.validate(Data("not automerge".utf8)))
    }

    /// Automerge reads no bytes as a new document, but for a file they are an interrupted write.
    func testEmptyFile_IsUnreadable() throws {
        let document = try SpaceDocument(contents: DocumentSchema.makeEmptyDocument().save())

        for read in [{ _ = try SpaceDocument(contents: Data()) }, { _ = try document.applyRemoteContents(Data()) }] {
            XCTAssertThrowsError(try read()) { error in
                guard case .unreadable = error as? DocumentOpenError else {
                    return XCTFail("expected .unreadable, got \(error)")
                }
            }
        }
    }

    func testApplyRemoteContents_UnreadableBytes_ThrowsAndChangesNothing() throws {
        let document = try SpaceDocument(contents: DocumentSchema.makeEmptyDocument().save())
        let heads = document.automerge.heads()

        XCTAssertThrowsError(try document.applyRemoteContents(Data("not automerge".utf8)))
        XCTAssertEqual(document.automerge.heads(), heads)
    }

    func testMergeConflictCopies_OneUnreadable_MergesNone() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let document = try SpaceDocument(contents: base.save())
        let copy = try SpaceDocument(contents: base.save())
        try write(makeTransaction(id: "from-copy"), into: copy.automerge)
        let heads = document.automerge.heads()

        XCTAssertThrowsError(try document.mergeConflictCopies([
            SpaceFileConflictCopy(id: "readable", contents: copy.contentsForWrite()),
            SpaceFileConflictCopy(id: "broken", contents: Data("broken".utf8))
        ]))

        XCTAssertEqual(document.automerge.heads(), heads)
        XCTAssertEqual(try transactionIds(in: document.automerge), [])
    }

    func testMergeConflictCopies_CopyOfAnotherSpace_IsLeftOutWhenItMustShareHistory() throws {
        let document = try SpaceDocument(contents: DocumentSchema.makeEmptyDocument().save())
        let otherSpace = try SpaceDocument(contents: DocumentSchema.makeEmptyDocument().save())
        try write(makeTransaction(id: "other"), into: otherSpace.automerge)
        let heads = document.automerge.heads()

        try document.mergeConflictCopies([
            SpaceFileConflictCopy(id: "kept", contents: otherSpace.contentsForWrite(), requiresSharedHistory: true)
        ])

        XCTAssertEqual(document.automerge.heads(), heads)
    }

    func testContentsForWrite_ReloadsToTheSameDocument() throws {
        let document = try SpaceDocument(contents: DocumentSchema.makeEmptyDocument().save())
        try write(makeTransaction(id: "tx-1"), into: document.automerge)
        _ = document.contentsForWrite()
        try write(makeTransaction(id: "tx-2"), into: document.automerge)

        let reloaded = try SpaceDocument(contents: document.contentsForWrite())

        XCTAssertEqual(reloaded.automerge.heads(), document.automerge.heads())
        XCTAssertEqual(try transactionIds(in: reloaded.automerge), ["tx-1", "tx-2"])
    }

    func testChanges_SinceHeads_ListsTheEntitiesWrittenAfter() throws {
        let document = try SpaceDocument(contents: DocumentSchema.makeEmptyDocument().save())
        let heads = document.automerge.heads()
        try write(makeTransaction(id: "tx-1"), into: document.automerge)

        XCTAssertEqual(document.changes(since: heads), .entities([.transaction: ["tx-1"]]))
    }

    func testEnsureCollections_CreatesMissingMapsOnce() throws {
        let document = Document()

        XCTAssertTrue(try DocumentSchema.ensureCollections(in: document))
        XCTAssertFalse(try DocumentSchema.ensureCollections(in: document))
        XCTAssertEqual(
            document.keys(obj: .ROOT).sorted(),
            (DocumentCollection.allCases.map(\.rawValue) + [Tombstones.mapKey]).sorted()
        )
    }

    func testSessionResolveConflictCopies_MergesDiscardsMarksForWritingAndNotifies() async throws {
        let base = DocumentSchema.makeEmptyDocument()
        let copy = try SpaceDocument(contents: base.save())
        try write(makeTransaction(id: "from-copy"), into: copy.automerge)
        let file = InMemorySpaceFile(contents: base.save())
        file.conflictCopyContents = [copy.contentsForWrite()]
        var notified: [DocumentChanges] = []
        let session = DocumentSession(file: file, document: nil) { notified.append($0) }
        _ = try await file.open()

        let merged = session.resolveConflictCopies(notify: true)

        XCTAssertTrue(merged)
        XCTAssertEqual(file.discardedConflictCopies, 1)
        XCTAssertTrue(file.needsWrite)
        XCTAssertEqual(notified, [.entities([.transaction: ["from-copy"]])])
        XCTAssertEqual(try transactionIds(in: XCTUnwrap(session.document).automerge), ["from-copy"])
    }

    func testSessionResolveConflictCopies_NothingNew_DiscardsWithoutWriting() async throws {
        let contents = DocumentSchema.makeEmptyDocument().save()
        let file = InMemorySpaceFile(contents: contents)
        file.conflictCopyContents = [contents]
        let session = DocumentSession(file: file, document: nil) { _ in }
        _ = try await file.open()

        XCTAssertFalse(session.resolveConflictCopies(notify: true))
        XCTAssertEqual(file.discardedConflictCopies, 1)
        XCTAssertFalse(file.needsWrite)
    }

    func testSessionRemoteContents_WritesBackOnlyWhatTheRemoteLacks() async throws {
        let base = DocumentSchema.makeEmptyDocument()
        let ahead = try SpaceDocument(contents: base.save())
        try write(makeTransaction(id: "remote"), into: ahead.automerge)
        let file = InMemorySpaceFile(contents: base.save())
        var notified: [DocumentChanges] = []
        let session = DocumentSession(file: file, document: nil) { notified.append($0) }
        _ = try await file.open()

        try session.spaceFileDidReceiveRemoteContents(ahead.contentsForWrite())
        XCTAssertFalse(file.needsWrite, "the remote has everything")
        XCTAssertEqual(notified, [.entities([.transaction: ["remote"]])])

        try session.spaceFileDidReceiveRemoteContents(base.save())
        XCTAssertTrue(file.needsWrite, "the remote went back to an older version")
    }

    func testSessionResolveConflictCopies_UnreadableCopy_KeepsEveryCopyAndWritesNothing() async throws {
        let file = InMemorySpaceFile(contents: DocumentSchema.makeEmptyDocument().save())
        file.conflictCopyContents = [Data("broken".utf8)]
        var notified: [DocumentChanges] = []
        let session = DocumentSession(file: file, document: nil) { notified.append($0) }
        _ = try await file.open()

        let merged = session.resolveConflictCopies(notify: true)

        XCTAssertFalse(merged)
        XCTAssertEqual(file.discardedConflictCopies, 0)
        XCTAssertFalse(file.needsWrite)
        XCTAssertTrue(notified.isEmpty)
    }

    func testSessionOpen_UnreadableFile_FailsWithUnreadable() async {
        let file = InMemorySpaceFile(contents: Data("not automerge".utf8))
        let session = DocumentSession(file: file, document: nil) { _ in }

        do {
            _ = try await file.open()
            XCTFail("expected the open to fail")
        } catch {
            guard case .unreadable = error as? DocumentOpenError else {
                return XCTFail("expected .unreadable, got \(error)")
            }
        }
        XCTAssertNil(session.document)
    }
}

// MARK: - Private Methods

private extension SpaceDocumentTests {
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

    func write(
        _ transaction: Transaction,
        into document: Document
    ) throws {
        _ = try AutomergeDiffWriter().write(
            transaction,
            collection: DocumentCollection.transaction.rawValue,
            id: transaction.id,
            into: document
        )
    }

    func transactionIds(in document: Document) throws -> [String] {
        try AutomergeEntityReader()
            .read(Transaction.self, collection: DocumentCollection.transaction.rawValue, from: document)
            .map(\.id)
            .sorted()
    }
}

/// A space file whose bytes live in memory.
private final class InMemorySpaceFile: SpaceFile {
    // MARK: - Public Variables

    let url = URL(fileURLWithPath: "/in-memory/space.keep")
    weak var delegate: SpaceFileDelegate?
    var contents: Data
    var conflictCopyContents: [Data] = []
    private(set) var discardedConflictCopies = 0
    private(set) var needsWrite = false

    // MARK: - Constructors

    init(contents: Data) {
        self.contents = contents
    }

    // MARK: - Public Methods

    func open() async throws -> SpaceFileVersion? {
        try delegate?.spaceFileDidOpen(with: contents)
        return nil
    }

    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult {
        if let delegate {
            contents = try delegate.spaceFileContentsForWrite()
        }
        return .written(nil)
    }

    func setNeedsWrite() {
        needsWrite = true
    }

    func conflictCopies() throws -> [SpaceFileConflictCopy] {
        conflictCopyContents.enumerated().map { SpaceFileConflictCopy(id: "\($0.offset)", contents: $0.element) }
    }

    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {
        discardedConflictCopies += copies.count
        conflictCopyContents = []
    }

    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        .unchanged
    }

    func close() async {}

    func closeDiscardingChanges() async {}
}
