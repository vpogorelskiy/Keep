import Automerge
@testable import AppleFileStorage
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import CoreUtilities
import StorageApi
import UIKit
import TestSupport
import XCTest

final class DocumentOpenFailureTests: XCTestCase {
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

    func testUnreadableFile_ConfigureThrowsUnreadableAndLeavesTheFileUntouched() async throws {
        let url = fileURL("a")
        let unreadable = Data("not an automerge document".utf8)
        try unreadable.write(to: url)
        let sut = makeStore(localURL: url)

        let error = await configureError(sut)

        guard case .unreadable = error else { return XCTFail("expected .unreadable, got \(String(describing: error))") }
        guard case .unavailable(.unreadable) = sut.documentAvailability else {
            return XCTFail("expected .unavailable(.unreadable), got \(sut.documentAvailability)")
        }
        XCTAssertEqual(try Data(contentsOf: url), unreadable)
    }

    func testStorageCalls_AfterAFailedOpen_ThrowUnavailableWithoutReopening() async throws {
        let url = fileURL("a")
        let unreadable = Data("not an automerge document".utf8)
        try unreadable.write(to: url)
        let sut = makeStore(localURL: url)
        _ = await configureError(sut)

        do {
            let _: [Account] = try await sut.fetchAll(type: Account.self)
            XCTFail("expected the read to fail")
        } catch let error as DocumentUnavailableError {
            guard case .unavailable(.unreadable) = error.availability else {
                return XCTFail("unexpected availability \(error.availability)")
            }
        }
        XCTAssertEqual(try Data(contentsOf: url), unreadable)
    }

    func testUnresolvableBookmark_FailsInsteadOfOpeningTheLocalFile() async throws {
        let localURL = fileURL("local")
        defaults.set(Data("not a bookmark".utf8), forKey: .iCloudSharingBookmark)
        let sut = makeStore(localURL: localURL)

        let error = await configureError(sut)

        XCTAssertEqual(error, .sharedFileUnreachable)
        XCTAssertFalse(FileManager.default.fileExists(atPath: localURL.path))
        XCTAssertNotNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
    }

    func testUnreadableSharedFile_FailsAndKeepsLocalFileAndLink() async throws {
        let sharedURL = fileURL("shared")
        let unreadable = Data("not an automerge document".utf8)
        try unreadable.write(to: sharedURL)
        let localURL = fileURL("local")
        let localData = try DocumentSchema.makeEmptyDocument().save()
        try localData.write(to: localURL)
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: localURL)

        let error = await configureError(sut)

        guard case .unreadable = error else { return XCTFail("expected .unreadable, got \(String(describing: error))") }
        XCTAssertEqual(try Data(contentsOf: sharedURL), unreadable)
        XCTAssertEqual(try Data(contentsOf: localURL), localData)
        XCTAssertNotNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
    }

    func testConfigure_WithALink_OpensTheSharedFileAndMovesNothing() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        let localURL = fileURL("local")
        let localData = try DocumentSchema.makeEmptyDocument().save()
        try localData.write(to: localURL)
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: localURL)

        try await sut.configure()

        let opened: Account? = try await sut.fetch(id: "shared-1")
        XCTAssertEqual(opened?.name, "Shared")
        XCTAssertEqual(try Data(contentsOf: localURL), localData)
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL("local.backup").path))
        XCTAssertNotNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
        XCTAssertTrue(sut.hasSharedFileLink)
    }

    func testMoveSharedDocumentToLocal_KeepsABackupAndClearsTheLink() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        let sharedData = try Data(contentsOf: sharedURL)
        let localURL = fileURL("local")
        let localData = try DocumentSchema.makeEmptyDocument().save()
        try localData.write(to: localURL)
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: localURL)
        try await sut.configure()

        try await sut.moveSharedDocumentToLocal()

        let moved: Account? = try await sut.fetch(id: "shared-1")
        XCTAssertEqual(moved?.name, "Shared")
        XCTAssertEqual(try Data(contentsOf: fileURL("local.backup")), localData)
        XCTAssertEqual(try Data(contentsOf: sharedURL), sharedData)
        XCTAssertNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
        XCTAssertEqual(sut.documentAvailability, .available)
    }

    func testMoveSharedDocumentToLocal_UnreadableSharedFile_ChangesNothing() async throws {
        let sharedURL = fileURL("shared")
        let unreadable = Data("not an automerge document".utf8)
        try unreadable.write(to: sharedURL)
        let localURL = fileURL("local")
        let localData = try DocumentSchema.makeEmptyDocument().save()
        try localData.write(to: localURL)
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: localURL)

        do {
            try await sut.moveSharedDocumentToLocal()
            XCTFail("expected the move to fail")
        } catch DocumentOpenError.unreadable {
            // Expected.
        }

        XCTAssertEqual(try Data(contentsOf: localURL), localData)
        XCTAssertNotNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
    }

    func testAutomaticOpen_PastTheTimeLimit_FailsAsTimedOut() async throws {
        let accessor = BlockingFileAccessor()
        let sut = makeStore(localURL: fileURL("local"), fileAccessor: accessor, automaticOpenTimeLimit: .milliseconds(50))

        let error = await configureError(sut)

        XCTAssertEqual(error, .timedOut)
        XCTAssertEqual(sut.documentAvailability, .unavailable(.timedOut))
    }

    func testUserChosenOpen_HasNoTimeLimitAndReportsItsOrigin() async throws {
        let localURL = fileURL("local")
        let accessor = BlockingFileAccessor()
        accessor.blocks = false
        // Long enough for the first open to finish on a busy machine.
        let sut = makeStore(localURL: localURL, fileAccessor: accessor, automaticOpenTimeLimit: .seconds(1))
        try await sut.configure()
        accessor.blocks = true

        let open = Task { try await sut.openExistingSharedFile(url: fileURL("other")) }
        await waitUntil { sut.documentAvailability == .opening(isDownloading: true, origin: .userChosen) }
        // Longer than the automatic limit: nothing may end the open but Cancel.
        try await Task.sleep(for: .milliseconds(1200))
        XCTAssertEqual(sut.documentAvailability, .opening(isDownloading: true, origin: .userChosen))

        sut.cancelOpening()

        let result = await open.result
        XCTAssertThrowsError(try result.get()) { XCTAssertEqual($0 as? DocumentOpenError, .cancelled) }
        XCTAssertEqual(sut.documentAvailability, .available)
    }

    func testOpenExistingSharedFile_MissingFile_KeepsTheCurrentDocument() async throws {
        let localURL = fileURL("local")
        let sut = makeStore(localURL: localURL)
        try await sut.configure()
        try await sut.save(Account(id: "local-1", name: "Local", type: .cash, currencyCode: "EUR"), id: "local-1")

        do {
            try await sut.openExistingSharedFile(url: fileURL("missing"))
            XCTFail("expected the open to fail")
        } catch {
            XCTAssertEqual(error as? DocumentOpenError, .missing)
        }

        XCTAssertEqual(sut.documentAvailability, .available)
        XCTAssertNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
        let kept: Account? = try await sut.fetch(id: "local-1")
        XCTAssertEqual(kept?.name, "Local")
    }

    func testCancelOpening_WhileWaitingForTheFile_LeavesTheStoreUnavailable() async throws {
        let localURL = fileURL("local")
        let accessor = BlockingFileAccessor()
        let sut = makeStore(localURL: localURL, fileAccessor: accessor)
        let open = Task { try await sut.configure() }
        while sut.documentAvailability != .opening(isDownloading: true) {
            await Task.yield()
        }

        sut.cancelOpening()

        let result = await open.result
        XCTAssertThrowsError(try result.get()) { XCTAssertEqual($0 as? DocumentOpenError, .cancelled) }
        XCTAssertEqual(sut.documentAvailability, .unavailable(.cancelled))

        // A later open (e.g. Retry) succeeds.
        accessor.blocks = false
        try await sut.configure()
        XCTAssertEqual(sut.documentAvailability, .available)
    }

    func testChangesSinceLastReflected_UnknownHeads_AreAll() async throws {
        let sut = makeStore(localURL: fileURL("local"))
        try await sut.configure()

        XCTAssertEqual(sut.changesSinceLastReflected(), .all)
    }

    func testChangesSinceLastReflected_FindsWhatReachedTheFileWhileClosed() async throws {
        let localURL = fileURL("local")
        let first = makeStore(localURL: localURL)
        try await first.configure()
        try await first.save(Account(id: "known", name: "Known", type: .cash, currencyCode: "EUR"), id: "known")
        let version = try XCTUnwrap(first.documentVersion)
        first.markReflected(version)

        let otherDevice = try Document(Data(contentsOf: localURL))
        let added = Account(id: "from-other-device", name: "Other", type: .cash, currencyCode: "EUR")
        _ = try AutomergeDiffWriter().write(added, collection: "Account", id: added.id, into: otherDevice)
        try otherDevice.save().write(to: localURL)

        let sut = makeStore(localURL: localURL)
        try await sut.configure()

        XCTAssertEqual(sut.changesSinceLastReflected(), .entities([.account: ["from-other-device"]]))
    }

    func testChangesSinceLastReflected_HeadsOfAnotherDocument_AreAll() async throws {
        let other = DocumentSchema.makeEmptyDocument()
        let sut = makeStore(localURL: fileURL("local"))
        try await sut.configure()

        sut.markReflected(other.heads().raw())

        XCTAssertEqual(sut.changesSinceLastReflected(), .all)
    }

    func testRecheck_SharedFileDeleted_BecomesUnavailableAndDoesNotRecreateIt() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: fileURL("local"))
        try await sut.configure()
        try FileManager.default.removeItem(at: sharedURL)

        await sut.recheckOpenSharedFile()

        XCTAssertEqual(sut.documentAvailability, .unavailable(.missing))
        // Asserting that no save recreates the file: give a save on close time to run.
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(FileManager.default.fileExists(atPath: sharedURL.path))
        XCTAssertNotNil(defaults.value(forKey: .iCloudSharingBookmark) as Data?)
    }

    func testRecheck_SharedFileCorrupted_BecomesUnavailableAndLeavesTheBytes() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: fileURL("local"))
        try await sut.configure()
        let garbage = Data("garbage".utf8)
        try garbage.write(to: sharedURL)

        await sut.recheckOpenSharedFile()

        guard case .unavailable(.unreadable) = sut.documentAvailability else {
            return XCTFail("expected .unavailable(.unreadable), got \(sut.documentAvailability)")
        }
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(try Data(contentsOf: sharedURL), garbage)
    }

    func testGoingToTheBackground_DoesNotRecreateADeletedSharedFile() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: fileURL("local"))
        try await sut.configure()
        try await sut.save(Account(id: "edited", name: "Edited", type: .cash, currencyCode: "EUR"), id: "edited")
        try FileManager.default.removeItem(at: sharedURL)

        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)

        // Asserting that no save recreates the file: give it time to run.
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertFalse(FileManager.default.fileExists(atPath: sharedURL.path))
    }

    func testSimulatedFileProblem_ClosesWithoutSavingAndTheFileCanReopen() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        let sharedData = try Data(contentsOf: sharedURL)
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: fileURL("local"))
        try await sut.configure()

        await sut.simulateFileProblemNow()

        guard case .unavailable = sut.documentAvailability else {
            return XCTFail("expected unavailable, got \(sut.documentAvailability)")
        }
        XCTAssertEqual(try Data(contentsOf: sharedURL), sharedData)

        sut.keepsFailingOpens = true
        let error = await configureError(sut)
        XCTAssertEqual(error, .readFailed(description: "Simulated"))

        sut.keepsFailingOpens = false
        try await sut.configure()
        XCTAssertEqual(sut.documentAvailability, .available)
    }

    func testSaving_AfterTheSharedFileWasDeleted_FailsInsteadOfRecreatingIt() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: fileURL("local"))
        try await sut.configure()
        try FileManager.default.removeItem(at: sharedURL)

        do {
            try await sut.save(Account(id: "edited", name: "Edited", type: .cash, currencyCode: "EUR"), id: "edited")
            XCTFail("expected the save to fail")
        } catch {}

        XCTAssertFalse(FileManager.default.fileExists(atPath: sharedURL.path))
    }

    func testOpeningAFileWithSharedHistory_RebuildsInsteadOfApplyingADifference() async throws {
        let localURL = fileURL("local")
        let sut = makeStore(localURL: localURL)
        try await sut.configure()
        try await sut.save(Account(id: "known", name: "Known", type: .cash, currencyCode: "EUR"), id: "known")
        sut.markReflected(try XCTUnwrap(sut.documentVersion))
        let other = try Document(Data(contentsOf: localURL))
        let added = Account(id: "other", name: "Other", type: .cash, currencyCode: "EUR")
        _ = try AutomergeDiffWriter().write(added, collection: "Account", id: added.id, into: other)
        let otherURL = fileURL("other")
        try other.save().write(to: otherURL)

        try await sut.openExistingSharedFile(url: otherURL)

        XCTAssertEqual(sut.changesSinceLastReflected(), .all)
    }

    func testRecheck_HealthySharedFile_StaysAvailable() async throws {
        let sharedURL = try makeSharedFile(accountId: "shared-1")
        try saveBookmark(to: sharedURL)
        let sut = makeLinkedStore(localURL: fileURL("local"))
        try await sut.configure()

        await sut.recheckOpenSharedFile()

        XCTAssertEqual(sut.documentAvailability, .available)
    }

    func testRecheck_LocalFile_IsNotChecked() async throws {
        let localURL = fileURL("local")
        let sut = makeStore(localURL: localURL)
        try await sut.configure()
        try FileManager.default.removeItem(at: localURL)

        await sut.recheckOpenSharedFile()

        XCTAssertEqual(sut.documentAvailability, .available)
    }
}

// MARK: - Private Methods

private extension DocumentOpenFailureTests {
    func fileURL(_ name: String) -> URL {
        tempDirectory.appendingPathComponent("\(name).\(AutomergeDocumentFileNaming.fileExtension)")
    }

    func makeStore(
        localURL: URL,
        fileAccessor: DocumentFileAccessing = DocumentFileAccessor(),
        automaticOpenTimeLimit: Duration = .seconds(15)
    ) -> AutomergeStoreImpl {
        AutomergeStoreImpl.appleFiles(
            fileURLOverride: localURL,
            bookmarks: BookmarkStore(userDefaultsStorage: defaults),
            fileAccessor: fileAccessor,
            reflectedHeadsStore: ReflectedHeadsStore(userDefaultsStorage: defaults),
            automaticOpenTimeLimit: automaticOpenTimeLimit
        )
    }

    /// A store that follows the sharing link. `fileURLOverride` would make it ignore the link.
    func makeLinkedStore(localURL: URL) -> AutomergeStoreImpl {
        AutomergeStoreImpl.appleFiles(
            bookmarks: BookmarkStore(userDefaultsStorage: defaults),
            documentFileManager: FixedLocalFileManager(localURL: localURL)
        )
    }

    func makeSharedFile(accountId: String) throws -> URL {
        let url = fileURL("shared")
        let document = DocumentSchema.makeEmptyDocument()
        let account = Account(id: accountId, name: "Shared", type: .cash, currencyCode: "EUR")
        _ = try AutomergeDiffWriter().write(account, collection: "Account", id: accountId, into: document)
        try document.save().write(to: url)
        return url
    }

    func saveBookmark(to url: URL) throws {
        let bookmark = try url.bookmarkData(options: [.minimalBookmark], includingResourceValuesForKeys: nil, relativeTo: nil)
        defaults.set(bookmark, forKey: .iCloudSharingBookmark)
    }

    func configureError(_ sut: AutomergeStoreImpl) async -> DocumentOpenError? {
        do {
            try await sut.configure()
            XCTFail("expected configure to fail")
            return nil
        } catch {
            return error as? DocumentOpenError
        }
    }
}

/// Puts the default local file in the test's temporary directory.
private struct FixedLocalFileManager: DocumentFileManaging {
    let localURL: URL
    private let real = DocumentFileManager()

    func defaultLocalFileURL() -> URL { localURL }
    func ensureFileExists(at url: URL, initialData: Data) { real.ensureFileExists(at: url, initialData: initialData) }
    func replaceKeepingBackup(at url: URL, with data: Data) throws { try real.replaceKeepingBackup(at: url, with: data) }
    func writeTemporaryDocumentCopy(data: Data) throws -> URL { try real.writeTemporaryDocumentCopy(data: data) }
    func writeNewDocument(name: String, data: Data) throws -> URL { try real.writeNewDocument(name: name, data: data) }
}

/// Behaves like a file iCloud is still downloading: waits until cancelled while `blocks` is true.
private final class BlockingFileAccessor: DocumentFileAccessing {
    var blocks = true

    func checkOpenFile(at url: URL, knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        .unchanged
    }

    func prepare(url: URL, isShared: Bool, onDownloading: @escaping () -> Void) async throws -> SecurityScopedAccess? {
        guard blocks else { return nil }
        onDownloading()
        do {
            try await Task.sleep(for: .seconds(60))
        } catch {
            throw DocumentOpenError.cancelled
        }
        return nil
    }
}
