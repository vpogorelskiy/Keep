import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import Combine
import CoreDomain
import StorageApi
import XCTest

final class DocumentConflictResolverTests: XCTestCase {
    var tempDirectory: URL!
    var provider: FakeConflictVersionProvider!
    var cancellables: Set<AnyCancellable> = []

    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        provider = FakeConflictVersionProvider()
    }

    override func tearDown() {
        cancellables.removeAll()
        try? FileManager.default.removeItem(at: tempDirectory)
        provider = nil
        super.tearDown()
    }

    func testResolveConflicts_MergesOfflineAdditionsFromBothVersions() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let local = base.fork()
        let remote = base.fork()
        try AutomergeEncoder(doc: local).encode(makeAccount(id: "local"), at: accountPath("local"))
        try AutomergeEncoder(doc: remote).encode(makeAccount(id: "remote"), at: accountPath("remote"))

        let fileURL = tempDirectory.appendingPathComponent("doc.keep")
        let version = try provider.addVersion(of: fileURL, document: remote, in: tempDirectory)

        let merged = try DocumentConflictResolver(versionProvider: provider)
            .resolveConflicts(of: fileURL, into: local)

        XCTAssertTrue(merged)
        XCTAssertEqual(try accountIds(in: local), ["local", "remote"])
        XCTAssertTrue(version.isResolved)
        XCTAssertEqual(provider.removedURLs, [fileURL])
    }

    func testEnsureCollections_CreatesMissingMapsOnce() throws {
        let document = Document()

        XCTAssertTrue(try DocumentSchema.ensureCollections(in: document))
        XCTAssertFalse(try DocumentSchema.ensureCollections(in: document))
        XCTAssertEqual(document.keys(obj: .ROOT).sorted(), (DocumentCollection.allCases.map(\.rawValue) + [Tombstones.mapKey]).sorted())
    }

    func testResolveConflicts_NoVersions_ReturnsFalseAndRemovesNothing() throws {
        let fileURL = tempDirectory.appendingPathComponent("doc.keep")

        let merged = try DocumentConflictResolver(versionProvider: provider)
            .resolveConflicts(of: fileURL, into: Document())

        XCTAssertFalse(merged)
        XCTAssertTrue(provider.removedURLs.isEmpty)
    }

    func testResolveConflicts_UnreadableVersion_ThrowsAndKeepsVersions() throws {
        let fileURL = tempDirectory.appendingPathComponent("doc.keep")
        let corruptURL = tempDirectory.appendingPathComponent("corrupt.keep")
        try Data("not automerge".utf8).write(to: corruptURL)
        let version = FakeConflictVersion(url: corruptURL)
        provider.versions[fileURL] = [version]

        XCTAssertThrowsError(
            try DocumentConflictResolver(versionProvider: provider).resolveConflicts(of: fileURL, into: Document())
        )
        XCTAssertFalse(version.isResolved)
        XCTAssertTrue(provider.removedURLs.isEmpty)
    }

    func testConfigure_WithConflictVersion_MergesItAndReportsTheChange() async throws {
        let fileURL = tempDirectory.appendingPathComponent("store.\(AutomergeDocumentFileNaming.fileExtension)")
        let base = DocumentSchema.makeEmptyDocument()
        try AutomergeEncoder(doc: base).encode(makeAccount(id: "current"), at: accountPath("current"))
        try base.save().write(to: fileURL)

        let offline = base.fork()
        try AutomergeEncoder(doc: offline).encode(makeAccount(id: "offline"), at: accountPath("offline"))
        _ = try provider.addVersion(of: fileURL, document: offline, in: tempDirectory)

        let sut = AutomergeStoreImpl(
            fileURLOverride: fileURL,
            bookmarkStore: BookmarkStore(userDefaultsStorage: MockUserDefaultsStorage()),
            conflictResolver: DocumentConflictResolver(versionProvider: provider),
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: MockUserDefaultsStorage())
        )
        sut.markReflected(base.heads().raw())

        try await sut.configure()

        XCTAssertEqual(sut.changesSinceLastReflected(), .entities([.account: ["offline"]]))
        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["current", "offline"])
        XCTAssertEqual(provider.removedURLs, [fileURL])

        let reloaded = try Document(Data(contentsOf: fileURL))
        XCTAssertEqual(try accountIds(in: reloaded), ["current", "offline"], "merged result is saved to disk")
    }
}

// MARK: - Helpers

private extension DocumentConflictResolverTests {
    func makeAccount(id: String) -> Account {
        Account(id: id, name: id, type: .cash, currencyCode: "USD", initialBalance: 0, transactionsBalance: 0)
    }

    func accountPath(_ id: String) -> [AnyCodingKey] {
        [AnyCodingKey(DocumentCollection.account.rawValue), AnyCodingKey(id)]
    }

    func accountIds(in document: Document) throws -> Set<String> {
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: DocumentCollection.account.rawValue) else {
            return []
        }
        return Set(document.keys(obj: collectionId))
    }
}

// MARK: - Fakes

final class FakeConflictVersion: DocumentConflictVersion {
    let url: URL
    private(set) var isResolved = false

    init(url: URL) {
        self.url = url
    }

    func markResolved() {
        isResolved = true
    }
}

final class FakeConflictVersionProvider: DocumentConflictVersionProviding {
    var versions: [URL: [FakeConflictVersion]] = [:]
    private(set) var removedURLs: [URL] = []

    func addVersion(of fileURL: URL, document: Document, in directory: URL) throws -> FakeConflictVersion {
        let versionURL = directory.appendingPathComponent("conflict-\(UUID().uuidString).keep")
        try document.save().write(to: versionURL)
        let version = FakeConflictVersion(url: versionURL)
        versions[fileURL, default: []].append(version)
        return version
    }

    func unresolvedVersions(of fileURL: URL) -> [DocumentConflictVersion] {
        versions[fileURL] ?? []
    }

    func removeOtherVersions(of fileURL: URL) throws {
        removedURLs.append(fileURL)
        versions[fileURL] = nil
    }
}
