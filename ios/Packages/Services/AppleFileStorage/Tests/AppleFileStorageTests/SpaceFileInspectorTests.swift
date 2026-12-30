@testable import AppleFileStorage
import AutomergeStoreApi
import StorageApi
import XCTest

/// What the inspector reports for files handed to the app.
final class SpaceFileInspectorTests: XCTestCase {
    // MARK: - iCloud details

    func testInspect_SharedViewOnlyFileOfSomeoneElse_ReportsRoleOwnerAndPermission() async throws {
        let url = URL(fileURLWithPath: "/tmp/Family space.keep")
        var snapshot = FileResourceSnapshot()
        snapshot.isUbiquitous = true
        snapshot.isShared = true
        snapshot.role = .participant
        snapshot.ownerName = PersonNameComponents(givenName: "Alex")
        snapshot.permission = .viewOnly
        let sut = makeSUT(resources: FakeResources(snapshots: [url.path: snapshot]))

        let facts = try await sut.inspect(url: url) { _ in }

        XCTAssertEqual(facts.spaceName, "Family space")
        XCTAssertTrue(facts.isInICloud)
        XCTAssertTrue(facts.isShared)
        XCTAssertEqual(facts.role, .participant)
        XCTAssertEqual(facts.ownerName?.givenName, "Alex")
        XCTAssertEqual(facts.permission, .viewOnly)
        XCTAssertEqual(facts.content, .readable)
        XCTAssertFalse(facts.isActiveFile)
    }

    func testInspect_SamePathAsTheLink_IsTheActiveFile() async throws {
        let url = URL(fileURLWithPath: "/tmp/Family space.keep")
        let sut = makeSUT(linked: url, resources: FakeResources(snapshots: [url.path: FileResourceSnapshot()]))

        let facts = try await sut.inspect(url: url) { _ in }

        XCTAssertTrue(facts.isActiveFile)
    }

    func testInspect_SameFileIdentifierAsTheLink_IsTheActiveFile() async throws {
        let incoming = URL(fileURLWithPath: "/tmp/incoming/Family space.keep")
        let linked = URL(fileURLWithPath: "/tmp/linked/Family space.keep")
        var same = FileResourceSnapshot()
        same.identifier = AnyHashable("file-1")
        let sut = makeSUT(linked: linked, resources: FakeResources(snapshots: [incoming.path: same, linked.path: same]))

        let facts = try await sut.inspect(url: incoming) { _ in }

        XCTAssertTrue(facts.isActiveFile)
    }

    func testInspect_OtherFile_IsNotTheActiveFile() async throws {
        let incoming = URL(fileURLWithPath: "/tmp/incoming/Trip.keep")
        let linked = URL(fileURLWithPath: "/tmp/linked/Family space.keep")
        var first = FileResourceSnapshot()
        first.identifier = AnyHashable("file-1")
        var second = FileResourceSnapshot()
        second.identifier = AnyHashable("file-2")
        let sut = makeSUT(linked: linked, resources: FakeResources(snapshots: [incoming.path: first, linked.path: second]))

        let facts = try await sut.inspect(url: incoming) { _ in }

        XCTAssertFalse(facts.isActiveFile)
    }

    func testInspect_UnreachableFile_ThrowsTheOpenError() async {
        let url = URL(fileURLWithPath: "/tmp/gone.keep")
        let sut = makeSUT(resources: FakeResources(snapshots: [:]))

        do {
            _ = try await sut.inspect(url: url) { _ in }
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .missing)
        }
    }

    func testLinkedFileFacts_DetailsUnreadable_StillNamesTheLinkedFile() async {
        let linked = URL(fileURLWithPath: "/tmp/Family space.keep")
        let sut = makeSUT(linked: linked, resources: FakeResources(snapshots: [:]))

        let facts = await sut.linkedFileFacts()

        XCTAssertEqual(facts?.spaceName, "Family space")
        XCTAssertEqual(facts?.isActiveFile, true)
        XCTAssertNil(facts?.role)
    }

    func testInspect_PlainCopy_IsNotInICloudOrShared() async throws {
        let url = URL(fileURLWithPath: "/tmp/Inbox/Family space.keep")
        let sut = makeSUT(resources: FakeResources(snapshots: [url.path: FileResourceSnapshot()]))

        let facts = try await sut.inspect(url: url) { _ in }

        XCTAssertFalse(facts.isInICloud)
        XCTAssertFalse(facts.isShared)
        XCTAssertNil(facts.role)
        XCTAssertNil(facts.permission)
    }

    func testInspect_NotDownloadedYet_ReportsDownloading() async throws {
        let url = URL(fileURLWithPath: "/tmp/Family space.keep")
        let sut = SpaceFileInspector(
            bookmarks: FakeBookmarks(url: nil),
            fileAccessor: PassThroughFileAccessor(downloads: true),
            resources: FakeResources(snapshots: [url.path: FileResourceSnapshot()]),
            contentCheck: { _ in .readable }
        )
        let downloading = DownloadFlag()

        _ = try await sut.inspect(url: url) { _ in downloading.set() }

        XCTAssertTrue(downloading.value)
    }

    func testInspect_ReportsTheContentCheckOfTheFileBytes() async throws {
        let url = URL(fileURLWithPath: "/tmp/Family space.keep")
        let checked = CheckedBytes()
        let sut = SpaceFileInspector(
            bookmarks: FakeBookmarks(url: nil),
            fileAccessor: PassThroughFileAccessor(),
            resources: FakeResources(snapshots: [url.path: FileResourceSnapshot()]),
            contentCheck: { data in
                checked.set(data)
                return .newerFormat
            }
        )

        let facts = try await sut.inspect(url: url) { _ in }

        XCTAssertEqual(facts.content, .newerFormat)
        XCTAssertEqual(checked.value, FakeResources.contents)
    }

    func testLinkedFileFacts_WithoutLink_IsNil() async {
        let sut = makeSUT(resources: FakeResources(snapshots: [:]))

        let facts = await sut.linkedFileFacts()

        XCTAssertNil(facts)
    }
}

// MARK: - Private Methods

private extension SpaceFileInspectorTests {
    func makeSUT(linked: URL? = nil, resources: FakeResources) -> SpaceFileInspector {
        SpaceFileInspector(
            bookmarks: FakeBookmarks(url: linked),
            fileAccessor: PassThroughFileAccessor(),
            resources: resources,
            contentCheck: { _ in .readable }
        )
    }
}

// MARK: - Fakes

private final class FakeBookmarks: BookmarkStoring {
    // MARK: - Public Variables

    var hasBookmark: Bool { url != nil }

    // MARK: - Constructors

    init(url: URL?) {
        self.url = url
    }

    // MARK: - Public Methods

    func resolveSharedFileURL() -> URL? { url }
    func saveBookmark(for url: URL) throws {}
    func clearBookmark() {}

    // MARK: - Private Variables

    private let url: URL?
}

private final class PassThroughFileAccessor: DocumentFileAccessing {
    // MARK: - Constructors

    init(downloads: Bool = false) {
        self.downloads = downloads
    }

    // MARK: - Public Methods

    func prepare(url: URL, isShared: Bool, onDownloading: @escaping () -> Void) async throws -> SecurityScopedAccess? {
        if downloads { onDownloading() }
        return nil
    }

    func checkOpenFile(at url: URL, knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        .unchanged
    }

    // MARK: - Private Variables

    private let downloads: Bool
}

/// Set from a `@Sendable` callback.
private final class DownloadFlag: @unchecked Sendable {
    private(set) var value = false

    func set() { value = true }
}

/// The bytes a `@Sendable` content check received.
private final class CheckedBytes: @unchecked Sendable {
    private(set) var value: Data?

    func set(_ data: Data) { value = data }
}

private struct FakeResources: FileResourceReading {
    static let contents = Data("space file bytes".utf8)

    let snapshots: [String: FileResourceSnapshot]

    func snapshot(of url: URL) throws -> FileResourceSnapshot {
        guard let snapshot = snapshots[url.path] else { throw CocoaError(.fileReadNoSuchFile) }
        return snapshot
    }

    func contents(of url: URL) throws -> Data {
        Self.contents
    }
}
