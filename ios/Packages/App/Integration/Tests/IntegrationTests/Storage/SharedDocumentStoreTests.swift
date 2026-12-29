import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import DocumentFileStorage
import LocalFileStorage
import StorageApi
import TestSupport
import XCTest

/// The store over a document in another app's storage (ADR 0085), the way Android keeps a shared space.
final class SharedDocumentStoreTests: XCTestCase {
    private let url = URL(string: "content://documents/space.keep")!
    private var directory: URL!
    private var access: InMemoryDocumentAccess!
    private var linkStorage: MockUserDefaultsStorage!
    private var headsStorage: MockUserDefaultsStorage!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        access = InMemoryDocumentAccess()
        linkStorage = MockUserDefaultsStorage()
        headsStorage = MockUserDefaultsStorage()
        let document = DocumentSchema.makeEmptyDocument()
        try add("first", to: document)
        access.documents[url] = document.save()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testSave_AfterAnotherDeviceWrote_KeepsBothChanges() async throws {
        let sut = try await openStore()
        try writeOnAnotherDevice("other")

        try await sut.save(makeAccount("mine"), id: "mine")

        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine", "other"] }
        XCTAssertEqual(try sharedAccountIds(), ["first", "mine", "other"])
    }

    /// The form the user saved waits for the save, and the other app's storage can take many seconds.
    func testSave_WhileTheStorageHangs_ReturnsAndWritesLater() async throws {
        let sut = try await openStore()
        let gate = AsyncGate()
        access.readGate = gate

        try await sut.save(makeAccount("one"), id: "one")
        try await sut.save(makeAccount("two"), id: "two")

        XCTAssertEqual(try sharedAccountIds(), ["first"])
        await gate.open()
        await waitUntil { (try? self.sharedAccountIds()) == ["first", "one", "two"] }
        XCTAssertEqual(try sharedAccountIds(), ["first", "one", "two"])
    }

    /// Leaving takes the data along, and the others keep the last change too.
    func testDisableSharing_RightAfterASave_StillMergesItIntoAChangedFile() async throws {
        let sut = try await openStore()
        try writeOnAnotherDevice("other")
        try await sut.save(makeAccount("mine"), id: "mine")

        try await sut.disableSharing()

        XCTAssertEqual(try sharedAccountIds(), ["first", "mine", "other"])
        XCTAssertEqual(keptCopies(), [])
    }

    func testRecheck_AfterAnotherDeviceWrote_BringsItsChangeInWithoutWritingBack() async throws {
        let sut = try await openStore()
        try writeOnAnotherDevice("other")
        let shared = access.documents[url]

        await sut.recheckOpenSharedFile()

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["first", "other"])
        XCTAssertEqual(access.documents[url], shared)
    }

    /// The write failed and the app was killed: the next launch has to bring the change back.
    func testConfigure_AfterAWriteThatNeverReachedTheFile_MergesAndWritesTheChange() async throws {
        let killed = try await openStore()
        access.failsWrites = true
        try await killed.save(makeAccount("unsent"), id: "unsent")
        XCTAssertEqual(try sharedAccountIds(), ["first"])
        access.failsWrites = false
        try writeOnAnotherDevice("other")

        let sut = makeStore()
        try await sut.configure()

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["first", "other", "unsent"])
        await waitUntil { (try? self.sharedAccountIds()) == ["first", "other", "unsent"] }
        XCTAssertEqual(try sharedAccountIds(), ["first", "other", "unsent"])
    }

    /// Two writers without a conditional write: the later one replaces the file.
    func testConfigure_AfterAnotherDeviceOverwroteAChange_WritesItAgain() async throws {
        let before = try XCTUnwrap(access.documents[url])
        let overwritten = try await openStore()
        try await overwritten.save(makeAccount("mine"), id: "mine")
        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine"] }
        access.documents[url] = before
        try writeOnAnotherDevice("other")

        try await makeStore().configure()

        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine", "other"] }
        XCTAssertEqual(try sharedAccountIds(), ["first", "mine", "other"])
    }

    func testConfigure_WhenTheFileNowHoldsAnotherSpace_LeavesTheKeptChangesOut() async throws {
        let sut = try await openStore()
        try await sut.save(makeAccount("mine"), id: "mine")
        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine"] }
        let other = DocumentSchema.makeEmptyDocument()
        try add("elsewhere", to: other)
        access.documents[url] = other.save()

        try await makeStore().configure()

        XCTAssertEqual(try sharedAccountIds(), ["elsewhere"])
    }

    func testMoveToLocal_AfterAWriteThatNeverReachedTheFile_TakesTheChangeAlong() async throws {
        let killed = try await openStore()
        access.failsWrites = true
        try await killed.save(makeAccount("unsent"), id: "unsent")

        let sut = makeStore()
        try await sut.moveSharedDocumentToLocal()

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["first", "unsent"])
        XCTAssertFalse(sut.hasSharedFileLink)
    }

    func testOpenCopyLocally_OfAnotherSpace_LeavesNothingOfTheOldOne() async throws {
        let sut = try await openStore()
        access.failsWrites = true
        try await sut.save(makeAccount("unsent"), id: "unsent")
        let copyURL = try addCopy(of: "elsewhere")

        try await sut.openCopyLocally(from: copyURL)

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["elsewhere"])
        XCTAssertFalse(sut.hasSharedFileLink)
        XCTAssertEqual(try sharedAccountIds(), ["first"])
        await waitUntil { self.keptCopies().isEmpty }
        XCTAssertEqual(keptCopies(), [])
    }

    /// The user asked for what the file holds, not for this device's changes to it.
    func testOpenCopyLocally_OfAFileWithKeptChanges_TakesOnlyTheFile() async throws {
        let killed = try await openStore()
        access.failsWrites = true
        try await killed.save(makeAccount("unsent"), id: "unsent")

        let sut = makeStore()
        try await sut.openCopyLocally(from: url)

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["first"])
    }

    func testOpenCopyLocally_OverALocalSpace_ReplacesItWithoutABackup() async throws {
        let sut = makeStore()
        try await sut.configure()
        try await sut.save(makeAccount("old"), id: "old")
        let copyURL = try addCopy(of: "elsewhere")

        try await sut.openCopyLocally(from: copyURL)

        let reopened = makeStore()
        try await reopened.configure()
        let accounts = try await reopened.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["elsewhere"])
        let files = try FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("local").path)
        XCTAssertEqual(files.count, 1, "\(files)")
    }

    func testConfigure_WhenTheFileCantBeRead_WritesNothing() async throws {
        _ = try await openStore()
        access.documents[url] = Data("not a space".utf8)

        do {
            try await makeStore().configure()
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(access.documents[url], Data("not a space".utf8))
        }
    }
}

// MARK: - Helpers

private extension SharedDocumentStoreTests {
    /// A store over the same link, documents and kept copies, like the app after a restart.
    func makeStore() -> AutomergeStoreImpl {
        AutomergeStoreImpl(
            fileProvider: DocumentSpaceFileProvider(
                localProvider: LocalSpaceFileProvider(directory: directory.appendingPathComponent("local", isDirectory: true)),
                access: access,
                workingCopyDirectory: directory.appendingPathComponent("copies", isDirectory: true),
                userDefaultsStorage: linkStorage
            ),
            userDefaultsStorage: headsStorage,
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: headsStorage)
        )
    }

    func openStore() async throws -> AutomergeStoreImpl {
        let store = makeStore()
        try await store.openExistingSharedFile(url: url)
        return store
    }

    func makeAccount(_ id: String) -> Account {
        Account(id: id, name: id, type: .cash, currencyCode: "USD", initialBalance: 0, transactionsBalance: 0)
    }

    func add(_ id: String, to document: Document) throws {
        try AutomergeEncoder(doc: document).encode(
            makeAccount(id),
            at: [AnyCodingKey(DocumentCollection.account.rawValue), AnyCodingKey(id)]
        )
    }

    func writeOnAnotherDevice(_ id: String) throws {
        let document = try Document(XCTUnwrap(access.documents[url])).fork()
        try add(id, to: document)
        access.documents[url] = document.save()
    }

    /// Adds a document of an unrelated space with one account.
    func addCopy(of accountId: String) throws -> URL {
        let copyURL = try XCTUnwrap(URL(string: "content://documents/copy.keep"))
        let document = DocumentSchema.makeEmptyDocument()
        try add(accountId, to: document)
        access.documents[copyURL] = document.save()
        return copyURL
    }

    func keptCopies() -> [String] {
        (try? FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("copies").path)) ?? []
    }

    func sharedAccountIds() throws -> Set<String> {
        let document = try Document(XCTUnwrap(access.documents[url]))
        guard case .Object(let accounts, .Map) = try document.get(obj: .ROOT, key: DocumentCollection.account.rawValue) else {
            return []
        }
        return Set(document.keys(obj: accounts))
    }
}

// MARK: - InMemoryDocumentAccess

private final class InMemoryDocumentAccess: DocumentAccess, @unchecked Sendable {
    var documents: [URL: Data] = [:]
    var failsWrites = false
    /// Holds reads back until the gate opens.
    var readGate: AsyncGate?

    func metadata(of url: URL) async throws -> DocumentMetadata {
        // No modification date, as from a provider that doesn't tell: every check reads the document.
        DocumentMetadata(name: nil, modificationDate: nil, size: try contents(of: url).count, isWritable: true)
    }

    func read(_ url: URL) async throws -> Data {
        await readGate?.wait()
        return try contents(of: url)
    }

    func write(
        _ contents: Data,
        to url: URL
    ) async throws {
        guard !failsWrites else { throw DocumentAccessError.unavailable(description: "offline") }
        documents[url] = contents
    }

    func hasPersistedAccess(to url: URL) -> Bool { true }
    func persistAccess(to url: URL) throws {}
    func releaseAccess(to url: URL) {}
}

// MARK: - Private Methods

private extension InMemoryDocumentAccess {
    func contents(of url: URL) throws -> Data {
        guard let contents = documents[url] else { throw DocumentAccessError.notFound }
        return contents
    }
}
