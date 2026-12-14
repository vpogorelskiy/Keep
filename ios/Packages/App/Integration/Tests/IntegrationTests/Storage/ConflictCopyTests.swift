import Automerge
@testable import AppleFileStorage
@testable import AutomergeStore
import AutomergeStoreApi
import Combine
import CoreDomain
import StorageApi
import XCTest

/// iCloud conflict copies (`NSFileVersion`, faked) merged by the store when it opens the file.
final class ConflictCopyTests: XCTestCase {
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

    func testConfigure_UnreadableConflictVersion_OpensAndKeepsEveryVersion() async throws {
        let fileURL = tempDirectory.appendingPathComponent("store.\(AutomergeDocumentFileNaming.fileExtension)")
        let base = DocumentSchema.makeEmptyDocument()
        try AutomergeEncoder(doc: base).encode(makeAccount(id: "current"), at: accountPath("current"))
        try base.save().write(to: fileURL)
        let readable = base.fork()
        try AutomergeEncoder(doc: readable).encode(makeAccount(id: "offline"), at: accountPath("offline"))
        let readableVersion = try provider.addVersion(of: fileURL, contents: readable.save(), in: tempDirectory)
        let corruptVersion = try provider.addVersion(of: fileURL, contents: Data("not automerge".utf8), in: tempDirectory)
        let sut = AutomergeStoreImpl.appleFiles(
            fileURLOverride: fileURL,
            bookmarks: BookmarkStore(userDefaultsStorage: MockUserDefaultsStorage()),
            conflictVersions: provider,
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: MockUserDefaultsStorage())
        )

        try await sut.configure()

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["current"], "a copy that can't be read merges nothing")
        XCTAssertTrue(provider.removedURLs.isEmpty)
        XCTAssertFalse(readableVersion.isResolved)
        XCTAssertFalse(corruptVersion.isResolved)
    }

    func testConfigure_WithConflictVersion_MergesItAndReportsTheChange() async throws {
        let fileURL = tempDirectory.appendingPathComponent("store.\(AutomergeDocumentFileNaming.fileExtension)")
        let base = DocumentSchema.makeEmptyDocument()
        try AutomergeEncoder(doc: base).encode(makeAccount(id: "current"), at: accountPath("current"))
        try base.save().write(to: fileURL)

        let offline = base.fork()
        try AutomergeEncoder(doc: offline).encode(makeAccount(id: "offline"), at: accountPath("offline"))
        let version = try provider.addVersion(of: fileURL, contents: offline.save(), in: tempDirectory)

        let sut = AutomergeStoreImpl.appleFiles(
            fileURLOverride: fileURL,
            bookmarks: BookmarkStore(userDefaultsStorage: MockUserDefaultsStorage()),
            conflictVersions: provider,
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: MockUserDefaultsStorage())
        )
        sut.markReflected(base.heads().raw())

        try await sut.configure()

        XCTAssertEqual(sut.changesSinceLastReflected(), .entities([.account: ["offline"]]))
        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["current", "offline"])
        XCTAssertEqual(provider.removedURLs, [fileURL])
        XCTAssertTrue(version.isResolved)

        let reloaded = try Document(Data(contentsOf: fileURL))
        XCTAssertEqual(try accountIds(in: reloaded), ["current", "offline"], "merged result is saved to disk")
    }
}

// MARK: - Helpers

private extension ConflictCopyTests {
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

    func addVersion(of fileURL: URL, contents: Data, in directory: URL) throws -> FakeConflictVersion {
        let versionURL = directory.appendingPathComponent("conflict-\(UUID().uuidString).keep")
        try contents.write(to: versionURL)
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
