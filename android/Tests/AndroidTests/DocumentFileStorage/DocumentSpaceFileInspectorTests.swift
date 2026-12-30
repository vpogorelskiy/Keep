import CoreUtilities
@testable import DocumentFileStorage
import Foundation
import StorageApi
import XCTest

final class DocumentSpaceFileInspectorTests: XCTestCase {
    private let url = URL(string: "content://documents/Family%20space.keep")!
    private var directory: URL!
    private var access: FakeDocumentAccess!
    private var userDefaultsStorage: MockUserDefaultsStorage!
    private var provider: DocumentSpaceFileProvider!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        access = FakeDocumentAccess()
        access.put(Data("space".utf8), at: url)
        userDefaultsStorage = MockUserDefaultsStorage()
        provider = DocumentSpaceFileProvider(
            localProvider: StubLocalProvider(),
            access: access,
            workingCopyDirectory: directory,
            userDefaultsStorage: userDefaultsStorage
        )
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func test_inspect_aDocument_isASharedSpaceWithoutARole() async throws {
        let facts = try await makeInspector().inspect(url: url) { _ in }

        XCTAssertEqual(facts.spaceName, "Family space")
        XCTAssertTrue(facts.isShared)
        XCTAssertFalse(facts.isInICloud)
        XCTAssertFalse(facts.isActiveFile)
        XCTAssertNil(facts.role)
        XCTAssertEqual(facts.permission, .canEdit)
        XCTAssertEqual(facts.content, .readable)
        XCTAssertNotNil(facts.modificationDate)
    }

    func test_inspect_aReadOnlyDocument_isViewOnly() async throws {
        access.isWritable = false

        let facts = try await makeInspector().inspect(url: url) { _ in }

        XCTAssertEqual(facts.permission, .viewOnly)
    }

    func test_inspect_theLinkedDocument_isTheActiveFile() async throws {
        try provider.link(url)

        let facts = try await makeInspector().inspect(url: url) { _ in }

        XCTAssertTrue(facts.isActiveFile)
    }

    func test_inspect_reportsWhatTheContentCheckFound() async throws {
        let inspector = makeInspector { $0 == Data("space".utf8) ? .newerFormat : .readable }

        let facts = try await inspector.inspect(url: url) { _ in }

        XCTAssertEqual(facts.content, .newerFormat)
    }

    func test_inspect_aSlowRead_reportsADownloadWithTheName() async throws {
        access.readDelay = .milliseconds(200)
        let names = Names()

        _ = try await makeInspector(downloadNoticeDelay: .milliseconds(10)).inspect(url: url) { names.append($0) }

        XCTAssertEqual(names.values, ["Family space"])
    }

    func test_inspect_aFastRead_reportsNoDownload() async throws {
        let names = Names()

        _ = try await makeInspector(downloadNoticeDelay: .seconds(60)).inspect(url: url) { names.append($0) }

        XCTAssertEqual(names.values, [])
    }

    func test_inspect_aDeletedDocument_isMissing() async {
        access.delete(url)

        do {
            _ = try await makeInspector().inspect(url: url) { _ in }
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .missing)
        }
    }

    func test_inspect_cancelled_throwsTheCancellation() async {
        access.readDelay = .seconds(60)
        let inspector = makeInspector()
        let url = url
        let task = Task { try await inspector.inspect(url: url) { _ in } }

        task.cancel()

        do {
            _ = try await task.value
            XCTFail("expected an error")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
    }

    func test_linkedFileFacts_withoutALink_areNil() async {
        let facts = await makeInspector().linkedFileFacts()

        XCTAssertNil(facts)
    }

    func test_linkedFileFacts_whenTheStorageCantBeAsked_keepTheLastKnownName() async throws {
        try provider.link(url)
        let inspector = makeInspector()
        _ = await inspector.linkedFileFacts()
        access.failure = .unavailable(description: "offline")

        let facts = await inspector.linkedFileFacts()

        XCTAssertEqual(facts?.spaceName, "Family space")
        XCTAssertEqual(facts?.isActiveFile, true)
        XCTAssertNil(facts?.permission)
    }

    func test_linkedFileFacts_ofAnotherDocument_dontUseTheOldName() async throws {
        try provider.link(url)
        let inspector = makeInspector()
        _ = await inspector.linkedFileFacts()
        try provider.link(URL(string: "content://documents/2")!)
        access.failure = .unavailable(description: "offline")

        let facts = await inspector.linkedFileFacts()

        XCTAssertEqual(facts?.spaceName, AutomergeDocumentFileNaming.defaultBaseFileName)
    }
}

// MARK: - Private Methods

private extension DocumentSpaceFileInspectorTests {
    func makeInspector(
        downloadNoticeDelay: Duration = .seconds(60),
        contentCheck: @escaping @Sendable (Data) -> SpaceFileContent = { _ in .readable }
    ) -> DocumentSpaceFileInspector {
        DocumentSpaceFileInspector(
            fileProvider: provider,
            access: access,
            userDefaultsStorage: userDefaultsStorage,
            downloadNoticeDelay: downloadNoticeDelay,
            contentCheck: contentCheck
        )
    }
}

private final class Names: @unchecked Sendable {
    // MARK: - Public Variables

    var values: [String] { lock.withLock { names } }

    // MARK: - Public Methods

    func append(_ name: String) {
        lock.withLock { names.append(name) }
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var names: [String] = []
}
