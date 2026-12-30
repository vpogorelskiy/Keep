@testable import AppleFileStorage
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import CoreUtilities
import StorageApi
import XCTest

final class DocumentRebuildTests: XCTestCase {
    var tempDirectory: URL!
    var defaults: MockUserDefaultsStorage!

    override func setUp() {
        super.setUp()
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        defaults = MockUserDefaultsStorage()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
        super.tearDown()
    }

    func testAdoptLocally_FromABrokenSharedFile_HasEveryEntityAndLeavesTheSharedFileAlone() async throws {
        let sharedURL = fileURL("shared")
        let broken = Data("not an automerge document".utf8)
        try broken.write(to: sharedURL)
        try saveBookmark(to: sharedURL)
        let localURL = fileURL("local")
        let oldLocal = Data("old local file".utf8)
        try oldLocal.write(to: localURL)
        let sut = makeStore(localURL: localURL)

        try await sut.adoptRebuiltDocumentLocally(try await makeRebuiltData(sut))

        let accounts = try await sut.fetchAll(type: Account.self)
        let categories = try await sut.fetchAll(type: SpendingCategory.self)
        XCTAssertEqual(accounts.map(\.id), ["a1"])
        XCTAssertEqual(categories.map(\.id), ["c1"])
        XCTAssertEqual(try Data(contentsOf: sharedURL), broken)
        XCTAssertEqual(try Data(contentsOf: fileURL("local.backup")), oldLocal)
        XCTAssertNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
        XCTAssertEqual(sut.documentAvailability, .available)
        XCTAssertEqual(sut.changesSinceLastReflected(), .entities([:]), "the local store is what it was built from")
    }

    func testAdoptLocally_WhenTheFileCantBeWritten_KeepsTheLinkAndTheState() async throws {
        let sharedURL = fileURL("shared")
        try Data("broken".utf8).write(to: sharedURL)
        try saveBookmark(to: sharedURL)
        let unwritable = tempDirectory.appendingPathComponent("missing-folder/local.keep")
        let sut = makeStore(localURL: unwritable)

        do {
            try await sut.adoptRebuiltDocumentLocally(try await makeRebuiltData(sut))
            XCTFail("expected the adoption to fail")
        } catch {}

        XCTAssertNotNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
        XCTAssertEqual(sut.documentAvailability, .closed)
    }

    func testAdoptLocally_WhenTheNewFileCantBeOpened_RestoresTheOldFile() async throws {
        let sharedURL = fileURL("shared")
        try Data("broken".utf8).write(to: sharedURL)
        try saveBookmark(to: sharedURL)
        let localURL = fileURL("local")
        let oldLocal = try DocumentSchema.makeEmptyDocument().save()
        try oldLocal.write(to: localURL)
        let sut = AutomergeStoreImpl.appleFiles(
            fileURLOverride: localURL,
            bookmarks: BookmarkStore(userDefaultsStorage: defaults),
            documentFileManager: CorruptingFileManager(),
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: defaults),
            snapshotStore: FakeSnapshotStore()
        )

        do {
            try await sut.adoptRebuiltDocumentLocally(try await makeRebuiltData(sut))
            XCTFail("expected the adoption to fail")
        } catch {}

        XCTAssertEqual(try Data(contentsOf: localURL), oldLocal)
        XCTAssertNotNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
        XCTAssertEqual(sut.documentAvailability, .closed)
    }

    func testAdoptSharedFile_WhenItCantBeOpened_ChangesNothing() async throws {
        let oldSharedURL = fileURL("old-shared")
        try Data("broken".utf8).write(to: oldSharedURL)
        try saveBookmark(to: oldSharedURL)
        let bookmark: Data? = defaults.value(forKey: .iCloudSharingBookmark)
        let sut = makeStore(localURL: fileURL("local"))

        do {
            try await sut.adoptRebuiltSharedFile(at: fileURL("missing"))
            XCTFail("expected the adoption to fail")
        } catch {}

        XCTAssertEqual(defaults.value(forKey: .iCloudSharingBookmark) as Data?, bookmark)
        XCTAssertEqual(sut.documentAvailability, .closed)
    }

    func testAdoptSharedFile_LinksTheNewFileAndLeavesTheOldOneAlone() async throws {
        let oldSharedURL = fileURL("old-shared")
        let broken = Data("not an automerge document".utf8)
        try broken.write(to: oldSharedURL)
        try saveBookmark(to: oldSharedURL)
        let sut = makeStore(localURL: fileURL("local"))
        let newURL = fileURL("new-shared")
        try await makeRebuiltData(sut).write(to: newURL)

        try await sut.adoptRebuiltSharedFile(at: newURL)

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["a1"])
        XCTAssertEqual(try Data(contentsOf: oldSharedURL), broken)
        XCTAssertEqual(sut.sharingFileURL?.lastPathComponent, newURL.lastPathComponent)
        XCTAssertEqual(sut.documentAvailability, .available)
        XCTAssertEqual(sut.changesSinceLastReflected(), .entities([:]))
    }

    func testOpenCopyLocally_OpensTheCopyUnlinksAndLeavesTheSourceAlone() async throws {
        let sharedURL = fileURL("shared")
        try DocumentSchema.makeEmptyDocument().save().write(to: sharedURL)
        try saveBookmark(to: sharedURL)
        let sut = makeStore(localURL: fileURL("local"))
        try await sut.configure()
        let copyURL = fileURL("copy")
        let copyBytes = try await makeRebuiltData(sut)
        try copyBytes.write(to: copyURL)

        try await sut.openCopyLocally(from: copyURL)

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(accounts.map(\.id), ["a1"])
        XCTAssertNil(sut.sharingFileURL)
        XCTAssertEqual(try Data(contentsOf: copyURL), copyBytes)
        XCTAssertEqual(sut.documentAvailability, .available)
        // The copy replaces the data on this device: the local store rebuilds from it fully.
        XCTAssertEqual(sut.changesSinceLastReflected(), .all)
    }

    func testOpenCopyLocally_OverALocalSpace_LeavesNothingOfIt() async throws {
        let localURL = fileURL("local")
        let sut = makeStore(localURL: localURL)
        try await sut.configure()
        try await sut.save(Account(id: "old", name: "Old", type: .cash, currencyCode: "EUR"), id: "old")
        let copyURL = fileURL("copy")
        try await makeRebuiltData(sut).write(to: copyURL)

        try await sut.openCopyLocally(from: copyURL)
        try await sut.save(Account(id: "new", name: "New", type: .cash, currencyCode: "EUR"), id: "new")

        let accounts = try await sut.fetchAll(type: Account.self)
        XCTAssertEqual(Set(accounts.map(\.id)), ["a1", "new"])
        let written = makeStore(localURL: localURL)
        try await written.configure()
        let writtenAccounts = try await written.fetchAll(type: Account.self)
        XCTAssertEqual(Set(writtenAccounts.map(\.id)), ["a1", "new"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL("local.backup").path))
    }

    func testOpenCopyLocally_WhenTheCopyCantBeWritten_KeepsTheLink() async throws {
        let sharedURL = fileURL("shared")
        try DocumentSchema.makeEmptyDocument().save().write(to: sharedURL)
        try saveBookmark(to: sharedURL)
        let sut = makeStore(localURL: tempDirectory.appendingPathComponent("missing-folder/local.keep"))
        let copyURL = fileURL("copy")
        try await makeRebuiltData(sut).write(to: copyURL)

        do {
            try await sut.openCopyLocally(from: copyURL)
            XCTFail("expected the open to fail")
        } catch {}

        XCTAssertNotNil(sut.sharingFileURL)
    }

    func testOpenCopyLocally_UnreadableFile_KeepsTheLinkAndTheOpenDocument() async throws {
        let sharedURL = fileURL("shared")
        try DocumentSchema.makeEmptyDocument().save().write(to: sharedURL)
        try saveBookmark(to: sharedURL)
        let sut = makeStore(localURL: fileURL("local"))
        try await sut.configure()
        let copyURL = fileURL("copy")
        try Data("not a space".utf8).write(to: copyURL)

        do {
            try await sut.openCopyLocally(from: copyURL)
            XCTFail("expected the open to fail")
        } catch {}

        XCTAssertNotNil(sut.sharingFileURL)
        XCTAssertEqual(sut.documentAvailability, .available)
    }

    func testRecheck_ShareChangedToViewOnly_IsLost() async throws {
        let url = fileURL("shared")
        try DocumentSchema.makeEmptyDocument().save().write(to: url)
        let viewOnly = DocumentFileAccessor(sharedPermission: { _ in .readOnly })
        let canEdit = DocumentFileAccessor(sharedPermission: { _ in .readWrite })

        let lost = await viewOnly.checkOpenFile(at: url, knownVersion: nil)
        let fine = await canEdit.checkOpenFile(at: url, knownVersion: nil)

        XCTAssertEqual(lost, .lost(.accessDenied))
        if case .lost = fine { XCTFail("an editable share must stay usable") }
    }

    func testSnapshotOfOpenDocument_NeedsAnOpenDocument() async throws {
        let snapshots = FakeSnapshotStore()
        let sut = makeStore(localURL: fileURL("local"), snapshots: snapshots)

        XCTAssertFalse(try sut.saveSnapshotOfOpenDocument())
        XCTAssertEqual(snapshots.saved.count, 0)

        try await sut.configure()

        XCTAssertTrue(try sut.saveSnapshotOfOpenDocument())
        XCTAssertEqual(snapshots.saved.count, 1)
    }

    func testSnapshotStore_ExpiresAfter30DaysAndKeepsYoungerOnes() throws {
        let directory = tempDirectory.appendingPathComponent("Snapshots")
        var now = Date(timeIntervalSince1970: 1_000_000_000)
        let store = DocumentSnapshotStore(directory: directory, now: { now })

        try store.save(Data([1]))
        now = now.addingTimeInterval(29 * 24 * 60 * 60)
        try store.save(Data([2]))
        store.deleteExpired()
        XCTAssertEqual(try snapshotContents(in: directory), [Data([1]), Data([2])])

        now = now.addingTimeInterval(2 * 24 * 60 * 60)
        store.deleteExpired()

        XCTAssertEqual(try snapshotContents(in: directory), [Data([2])])
    }

    func testSnapshotStore_DeleteAll() throws {
        let directory = tempDirectory.appendingPathComponent("Snapshots")
        let store = DocumentSnapshotStore(directory: directory)
        try store.save(Data([1]))

        store.deleteAll()

        XCTAssertEqual(try snapshotContents(in: directory), [])
    }
}

// MARK: - Private Methods

private extension DocumentRebuildTests {
    func fileURL(_ name: String) -> URL {
        tempDirectory.appendingPathComponent("\(name).\(AutomergeDocumentFileNaming.fileExtension)")
    }

    func makeStore(localURL: URL, snapshots: DocumentSnapshotStoring = FakeSnapshotStore()) -> AutomergeStoreImpl {
        AutomergeStoreImpl.appleFiles(
            fileURLOverride: localURL,
            bookmarks: BookmarkStore(userDefaultsStorage: defaults),
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: defaults),
            snapshotStore: snapshots
        )
    }

    func makeRebuiltData(_ sut: AutomergeStoreImpl) async throws -> Data {
        try await sut.makeRebuiltDocument { writer in
            let account = Account(id: "a1", name: "Cash", type: .cash, currencyCode: "EUR")
            let category = SpendingCategory(id: "c1", name: "Food", type: .expense)
            try writer.add([(entity: account, id: account.id)])
            try writer.add([(entity: category, id: category.id)])
        }
    }

    func saveBookmark(to url: URL) throws {
        let bookmark = try url.bookmarkData(options: [.minimalBookmark], includingResourceValuesForKeys: nil, relativeTo: nil)
        defaults.set(bookmark, forKey: .iCloudSharingBookmark)
    }

    func snapshotContents(in directory: URL) throws -> [Data] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return try files.map { try Data(contentsOf: $0) }.sorted { $0.first ?? 0 < $1.first ?? 0 }
    }
}

/// Writes unreadable bytes in place of the rebuilt document, so opening it fails after the replace.
private struct CorruptingFileManager: DocumentFileManaging {
    private let real = DocumentFileManager()

    func defaultLocalFileURL() -> URL { real.defaultLocalFileURL() }
    func ensureFileExists(at url: URL, initialData: Data) { real.ensureFileExists(at: url, initialData: initialData) }
    func replaceKeepingBackup(at url: URL, with data: Data) throws {
        try real.replaceKeepingBackup(at: url, with: Data("not an automerge document".utf8))
    }
    func writeTemporaryDocumentCopy(data: Data) throws -> URL { try real.writeTemporaryDocumentCopy(data: data) }
    func writeNewDocument(name: String, data: Data) throws -> URL { try real.writeNewDocument(name: name, data: data) }
}

private final class FakeSnapshotStore: DocumentSnapshotStoring {
    private(set) var saved: [Data] = []

    func save(_ data: Data) throws { saved.append(data) }
    func deleteExpired() {}
    func deleteAll() {}
}
