import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import DocumentFileStorage
import LocalFileStorage
import StorageApi
import TestSupport
import XCTest

/// The store over a document in another app's storage (ADR 0086), the way Android keeps a shared space.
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
        access.readGates[url] = gate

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
        // Asserting that nothing is written: let a background write run if there is one.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(access.writeCount, 0)
        XCTAssertEqual(access.documents[url], shared)
    }

    /// The write of the last save is still waiting for the storage when the user opens another space.
    func testOpenAnotherSpace_RightAfterASave_StillMergesItIntoTheOldFile() async throws {
        let sut = try await openStore()
        let otherURL = try addCopy(of: "elsewhere")
        try writeOnAnotherDevice("other")
        let gate = AsyncGate()
        access.readGates[url] = gate
        try await sut.save(makeAccount("mine"), id: "mine")

        try await sut.openExistingSharedFile(url: otherURL)
        await gate.open()

        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine", "other"] }
        XCTAssertEqual(try sharedAccountIds(), ["first", "mine", "other"])
        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["elsewhere"])
        XCTAssertEqual(sut.sharingFileURL, otherURL)
    }

    /// The document moves along, so what the last write merges must reach its new file as well.
    func testMoveToLocal_RightAfterASave_KeepsWhatTheLastWriteMerged() async throws {
        let sut = try await openStore()
        try writeOnAnotherDevice("other")
        let gate = AsyncGate()
        access.readGates[url] = gate
        try await sut.save(makeAccount("mine"), id: "mine")

        try await sut.moveSharedDocumentToLocal()
        await gate.open()

        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine", "other"] && self.keptCopies().isEmpty }
        XCTAssertEqual(try sharedAccountIds(), ["first", "mine", "other"])
        let reopened = makeStore()
        try await reopened.configure()
        let accounts = try await reopened.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["first", "mine", "other"])
    }

    /// The write failed and the app was killed: the next launch has to bring the change back.
    func testConfigure_AfterAWriteThatNeverReachedTheFile_MergesAndWritesTheChange() async throws {
        let killed = try await openStore()
        access.failsWrites = true
        try await killed.save(makeAccount("unsent"), id: "unsent")
        await waitUntil { self.access.failedWriteCount > 0 }
        try await killed.syncNow()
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

        let reopened = makeStore()
        try await reopened.configure()

        let accounts = try await reopened.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["elsewhere"])
        // Asserting that nothing else is written: let a background write run if there is one.
        try await Task.sleep(for: .milliseconds(50))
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

    /// The app was killed right after the storage emptied the document for a write. Automerge reads no bytes as a
    /// new document.
    func testConfigure_WhenAnInterruptedWriteLeftTheFileEmpty_BringsTheSpaceBack() async throws {
        let killed = try await openStore()
        try await killed.save(makeAccount("mine"), id: "mine")
        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine"] }
        access.documents[url] = Data()

        let sut = makeStore()
        try await sut.configure()

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["first", "mine"])
        await waitUntil { (try? self.sharedAccountIds()) == ["first", "mine"] }
        XCTAssertEqual(try sharedAccountIds(), ["first", "mine"])
    }

    /// Leaving a space ends that space's copy, not what another one still has to get.
    func testMoveToLocal_KeepsTheUnsentChangesOfAnotherSpace() async throws {
        let first = try await openStore()
        access.failsWrites = true
        try await first.save(makeAccount("unsent"), id: "unsent")
        try await first.syncNow()
        let otherURL = try addCopy(of: "elsewhere")
        // The app starts again, can't open the first space, and the user opens another one.
        let document = access.documents.removeValue(forKey: url)
        let second = makeStore()
        try? await second.configure()
        try await second.openExistingSharedFile(url: otherURL)
        try await second.moveSharedDocumentToLocal()
        access.documents[url] = document
        access.failsWrites = false

        let sut = makeStore()
        try await sut.openExistingSharedFile(url: url)

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["first", "unsent"])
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

/// The store writes in the background, so the state is behind a lock.
private final class InMemoryDocumentAccess: DocumentAccess, @unchecked Sendable {
    // MARK: - Public Variables

    var documents: [URL: Data] {
        get { locked { $0.documents } }
        set { locked { $0.documents = newValue } }
    }

    var failsWrites: Bool {
        get { locked { $0.failsWrites } }
        set { locked { $0.failsWrites = newValue } }
    }

    /// Hold back the reads of a document until they open.
    var readGates: [URL: AsyncGate] {
        get { locked { $0.readGates } }
        set { locked { $0.readGates = newValue } }
    }

    var writeCount: Int { locked { $0.writeCount } }
    var failedWriteCount: Int { locked { $0.failedWriteCount } }

    // MARK: - Public Methods

    func metadata(of url: URL) async throws -> DocumentMetadata {
        // No modification date, as from a provider that doesn't tell: every check reads the document.
        DocumentMetadata(name: nil, modificationDate: nil, size: try contents(of: url).count, isWritable: true)
    }

    func read(_ url: URL) async throws -> Data {
        await readGates[url]?.wait()
        return try contents(of: url)
    }

    func write(
        _ contents: Data,
        to url: URL
    ) async throws {
        try locked { state in
            guard !state.failsWrites else {
                state.failedWriteCount += 1
                throw DocumentAccessError.unavailable(description: "offline")
            }
            state.writeCount += 1
            state.documents[url] = contents
        }
    }

    func hasPersistedAccess(to url: URL) -> Bool { true }
    func persistAccess(to url: URL) throws {}
    func releaseAccess(to url: URL) {}

    // MARK: - Private Variables

    fileprivate struct State {
        var documents: [URL: Data] = [:]
        var failsWrites = false
        var readGates: [URL: AsyncGate] = [:]
        var writeCount = 0
        var failedWriteCount = 0
    }

    private let lock = NSLock()
    private var state = State()
}

// MARK: - Private Methods

private extension InMemoryDocumentAccess {
    func locked<T>(_ body: (inout State) throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body(&state)
    }

    func contents(of url: URL) throws -> Data {
        guard let contents = documents[url] else { throw DocumentAccessError.notFound }
        return contents
    }
}
