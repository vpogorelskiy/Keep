import Analytics
import Foundation
import SettingsApi
@testable import SharedAccess
import StorageApi
import TestSupport
import XCTest

/// Settings › Shared access: status, Share Space, Join, Stop / Leave.
@MainActor
final class SharedAccessViewModelTests: XCTestCase {
    private var deps: FakeSharedAccessDeps!
    private var sut: SharedAccessViewModel!

    override func setUp() async throws {
        try await super.setUp()
        deps = FakeSharedAccessDeps()
        sut = SharedAccessViewModel(deps: deps)
    }

    func testNotLinked_IsNotSetUp() async {
        sut.refresh()

        // Let the refresh task run; there's no state change to wait for.
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertNil(sut.status)
    }

    /// The linked file moved or was replaced while the screen is up.
    func testDocumentAvailabilityChange_ReloadsTheStatus() async {
        deps.inspector.linked = facts(role: .owner, owner: nil)
        let following = Task { await sut.start() }
        await waitUntil { self.sut.status?.role == .owner && self.deps.sharing.availability.readerCount == 1 }
        // The stream's first value reloads too: let it finish before the file changes.
        try? await Task.sleep(for: .milliseconds(50))
        deps.inspector.linked = facts(role: .participant, owner: "Alex")

        deps.sharing.availability.send(.opening(isDownloading: false))

        await waitUntil { self.sut.status?.role == .participant }
        following.cancel()
    }

    func testLinkedFileOfSomeoneElse_ShowsParticipantAndOwner() async {
        deps.inspector.linked = facts(role: .participant, owner: "Alex")

        sut.refresh()

        await waitUntil { self.sut.status?.role == .participant }
        XCTAssertEqual(sut.status?.spaceName, "Family space")
        XCTAssertEqual(sut.status?.ownerName?.givenName, "Alex")
    }

    func testOwnFileWithoutRole_IsOwner() async {
        deps.inspector.linked = facts(role: nil, owner: nil)

        sut.refresh()

        await waitUntil { self.sut.status?.role == .owner }
        XCTAssertNil(sut.status?.ownerName)
    }

    /// 1.0 doesn't show iCloud's sharing status: an own file nobody else can open is shown
    /// like a shared one, as its owner.
    func testOwnICloudFileNobodyElseCanOpen_IsShownAsOwner() async {
        deps.inspector.linked = facts(role: nil, owner: nil, isInICloud: true, isShared: false)

        sut.refresh()

        await waitUntil { self.sut.status != nil }
        XCTAssertEqual(sut.status?.role, .owner)
        XCTAssertNil(sut.status?.ownerName)
    }

    func testICloudDetailsUnreadable_IsShownAsOwner() async {
        deps.inspector.linked = facts(role: nil, owner: nil, isInICloud: false, isShared: false)

        sut.refresh()

        await waitUntil { self.sut.status != nil }
        XCTAssertEqual(sut.status?.role, .owner)
    }

    func testFilesAppURL_PointsToTheLinkedFile() async {
        deps.inspector.linked = facts(role: .owner, owner: nil)
        sut.refresh()
        await waitUntil { self.sut.status != nil }

        XCTAssertEqual(sut.filesAppURL?.absoluteString, "shareddocuments:///tmp/Family%20space.keep")
    }

    func testShareSpace_CreatesTheFileInTheAppFolder_ThenOpensTheShareSheetOnceTheSheetCloses() async {
        sut.isShowingShareSpace = true

        sut.shareSpace(name: "Trip")

        await waitUntil { self.deps.configured == ["Trip.keep"] && !self.sut.isShowingShareSpace }
        XCTAssertFalse(sut.isSharing)
        sut.shareSpaceSheetDidClose()
        XCTAssertTrue(sut.isSharing)
    }

    func testShareSpace_NameTaken_AsksBeforeReplacing() async throws {
        deps.folder = try makeFolder(containing: ["Trip.keep"])

        sut.shareSpace(name: "Trip")

        await waitUntil { self.sut.fileToReplace == "Trip" }
        XCTAssertTrue(deps.configured.isEmpty)
    }

    func testShareSpace_ReplaceConfirmed_WritesOverTheFile() async throws {
        deps.folder = try makeFolder(containing: ["Trip.keep"])
        sut.fileToReplace = "Trip"

        sut.shareSpace(name: "Trip", replacingExisting: true)

        await waitUntil { self.deps.configured == ["Trip.keep"] }
        XCTAssertNil(sut.fileToReplace)
    }

    func testShareSpace_FileNotDownloadedYet_StillCountsAsTaken() async throws {
        deps.folder = try makeFolder(containing: [".Trip.keep.icloud"])

        sut.shareSpace(name: "Trip")

        await waitUntil { self.sut.fileToReplace == "Trip" }
        XCTAssertTrue(deps.configured.isEmpty)
    }

    func testDefaultFileName_IsBudgetInEveryLanguage() {
        XCTAssertEqual(sut.defaultFileName, "Budget")
    }

    func testShareSpace_EmptyName_UsesTheDefaultName() async {
        sut.shareSpace(name: "")

        await waitUntil { self.deps.configured == ["Budget.keep"] }
    }

    func testShareSpace_ICloudDriveOff_ShowsWhy() async {
        deps.folder = nil

        sut.shareSpace(name: "Trip")

        await waitUntil { self.sut.error == .iCloudDriveOff }
        XCTAssertTrue(deps.configured.isEmpty)
    }

    func testJoin_OpensThePickerWithoutLookingUpTheICloudFolder() {
        sut.joinSpace()

        XCTAssertTrue(sut.isPickingFile)
        XCTAssertEqual(deps.folderLookups, 0)
    }

    func testJoin_HandsThePickedFileToTheIncomingFileFlow() {
        let url = URL(fileURLWithPath: "/tmp/Family.keep")

        sut.openPickedFile(url)

        XCTAssertEqual(deps.openedFiles, [url])
    }

    func testStopSharing_MovesThisIPhoneToLocalStorage() async {
        deps.inspector.linked = facts(role: .owner, owner: nil)
        sut.refresh()
        await waitUntil { self.sut.status != nil }
        sut.isConfirmingStop = true

        sut.stopUsingSharedSpace()

        await waitUntil { self.sut.status == nil }
        XCTAssertEqual(deps.recoveryLog, ["moveToLocalStorage"])
        XCTAssertFalse(sut.isConfirmingStop)
    }

    func testParticipant_LeaveMovesThisIPhoneToLocalStorage() async {
        deps.inspector.linked = facts(role: .participant, owner: "Alex")
        sut.refresh()
        await waitUntil { self.sut.status?.role == .participant }

        sut.stopUsingSharedSpace()

        await waitUntil { self.sut.status == nil }
        XCTAssertEqual(deps.recoveryLog, ["moveToLocalStorage"])
    }

    func testStopSharing_Fails_KeepsTheStatusAndSaysWhy() async {
        deps.inspector.linked = facts(role: .owner, owner: nil)
        deps.failMove = true
        sut.refresh()
        await waitUntil { self.sut.status != nil }

        sut.stopUsingSharedSpace()

        await waitUntil { self.sut.error != nil }
        XCTAssertNotNil(sut.status)
    }

    func testOffline_ShowsOffline() async {
        let following = Task { await sut.start() }

        deps.online.send(false)

        await waitUntil { self.sut.syncLine == .offline }
        following.cancel()
    }

    func testSyncStatus_ShowsSyncing() async {
        let following = Task { await sut.start() }

        deps.sync.send(.syncing)

        await waitUntil { self.sut.syncLine == .syncing }
        following.cancel()
    }

    func testFailedWrite_SaysItIsNotSavedUntilItIsWritten() async {
        let following = Task { await sut.start() }

        deps.sync.send(.error("behind"))
        await waitUntil { self.sut.syncLine == .notWritten }
        deps.online.send(false)
        await waitUntil { self.sut.syncLine == .offline }
        deps.online.send(true)
        await waitUntil { self.sut.syncLine == .notWritten }
        deps.sync.send(.synced)

        await waitUntil {
            if case .synced(.some) = self.sut.syncLine { true } else { false }
        }
        following.cancel()
    }

    // MARK: - A picked file

    func testPickedFile_HasNoRole() async {
        deps.storage = .pickedFile
        deps.inspector.linked = facts(role: nil, owner: nil, isInICloud: false, isShared: true)

        sut.refresh()

        await waitUntil { self.sut.status?.spaceName == "Family space" }
        XCTAssertNil(sut.status?.role)
    }

    /// People are invited in the app that stores the file, so no share sheet follows.
    func testPickedFile_AfterSaving_ClosesTheSheetWithoutTheShareSheet() async {
        deps.storage = .pickedFile
        sut.isShowingShareSpace = true

        sut.adoptExportedFile(URL(fileURLWithPath: "/tmp/Budget.keep"))
        await waitUntil { !self.sut.isWorking && !self.sut.isShowingShareSpace }
        sut.shareSpaceSheetDidClose()

        XCTAssertEqual(deps.configured, ["Budget.keep"])
        XCTAssertFalse(sut.isSharing)
    }

    func testPickedFile_TheNewFileCantBeUsed_SaysItWasNotSaved() async {
        deps.storage = .pickedFile
        deps.configure.error = NSError(domain: "drive", code: 1)
        sut.isShowingShareSpace = true

        sut.adoptExportedFile(URL(fileURLWithPath: "/tmp/Budget.keep"))

        await waitUntil { self.sut.error == .fileNotSaved }
        XCTAssertTrue(sut.isShowingShareSpace)
        XCTAssertEqual(deps.recorder.metadata, [["layer": "presentation", "operation": "open"]])
    }

    func testPickedFile_UsingTheNewFileIsCancelled_IsNotAnError() async {
        deps.storage = .pickedFile
        for error in [DocumentOpenError.cancelled, CancellationError()] as [Error] {
            deps.configure.error = error

            sut.adoptExportedFile(URL(fileURLWithPath: "/tmp/Budget.keep"))
            XCTAssertTrue(sut.isWorking)
            await waitUntil { !self.sut.isWorking }

            XCTAssertNil(sut.error)
            XCTAssertTrue(deps.recorder.metadata.isEmpty)
        }
    }

    /// The picker closes before the new file is written.
    func testPickedFile_WhileTheNewFileIsWritten_IsBusy() {
        deps.storage = .pickedFile
        XCTAssertFalse(sut.isBusy)

        sut.exportFileURL = URL(fileURLWithPath: "/tmp/Budget.keep")
        XCTAssertTrue(sut.isBusy)

        sut.exportFailed(NSError(domain: "drive", code: 1))
        XCTAssertFalse(sut.isBusy)
    }

    func testICloudDrive_WhileThePickerIsOpen_IsNotBusy() {
        sut.exportFileURL = URL(fileURLWithPath: "/tmp/Budget.keep")

        XCTAssertFalse(sut.isBusy)
    }

    func testExportFailed_SaysItWasNotSaved() {
        sut.exportFileURL = URL(fileURLWithPath: "/tmp/Budget.keep")

        sut.exportFailed(NSError(domain: "drive", code: 1))

        XCTAssertEqual(sut.error, .fileNotSaved)
        XCTAssertNil(sut.exportFileURL)
        XCTAssertEqual(deps.recorder.metadata, [["layer": "presentation", "operation": "save"]])
    }

    func testPickedFile_Leaving_ReportsAnUnknownRole() async {
        deps.storage = .pickedFile
        deps.inspector.linked = facts(role: nil, owner: nil, isInICloud: false, isShared: true)
        sut.refresh()
        await waitUntil { self.sut.status != nil }

        sut.stopUsingSharedSpace()

        await waitUntil { !self.deps.recorder.events.isEmpty }
        XCTAssertEqual(deps.recorder.events.first?.name, "shared_budget_left")
        XCTAssertEqual(deps.recorder.events.first?.parameters["role"], "unknown")
    }
}

// MARK: - Private Methods

private extension SharedAccessViewModelTests {
    func makeFolder(containing fileNames: [String]) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in fileNames {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        return folder
    }

    func facts(
        role: SharedFileRole?,
        owner: String?,
        isInICloud: Bool = true,
        isShared: Bool? = nil
    ) -> SpaceFileFacts {
        SpaceFileFacts(
            url: URL(fileURLWithPath: "/tmp/Family space.keep"),
            spaceName: "Family space",
            isActiveFile: true,
            isInICloud: isInICloud,
            isShared: isShared ?? (role != nil),
            role: role,
            ownerName: owner.map { PersonNameComponents(givenName: $0) },
            permission: .canEdit,
            modificationDate: nil,
            content: .readable
        )
    }
}

// MARK: - Fakes

@MainActor
private final class FakeSharedAccessDeps: SharedAccessViewModelDeps {
    var storage = SharedSpaceStorage.iCloudDrive
    let recorder = ErrorRecorder()
    let inspector = FakeInspector()
    let sharing = FakeSharing()
    let sync = AsyncStreamStub<SyncStatus>()
    let online = AsyncStreamStub<Bool>()
    var folder: URL? = FileManager.default.temporaryDirectory.appendingPathComponent("shared-access-tests")
    private(set) var configured: [String] = []
    private(set) var folderLookups = 0
    private(set) var openedFiles: [URL] = []
    private(set) var recoveryLog: [String] = []
    var failMove = false {
        didSet { recovery.moveError = failMove ? NSError(domain: "disk", code: 1) : nil }
    }
    private lazy var recovery = FakeRecovery { [weak self] in self?.recoveryLog.append($0) }
    private(set) lazy var configure = FakeConfigure { [weak self] in self?.configured.append($0) }

    var spaceFileInspector: SpaceFileInspecting { inspector }
    var cloudSharing: CloudSharingConfigurable { sharing }
    var documentRecovery: DocumentRecovering { recovery }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { configure }
    var analytics: any AnalyticsService { recorder }

    func syncStatusUpdates() -> AsyncStream<SyncStatus> { sync.makeStream() }
    func isOnlineUpdates() -> AsyncStream<Bool> { online.makeStream() }

    func iCloudFolderURL() async -> URL? {
        folderLookups += 1
        return folder
    }
    func openIncomingFile(_ url: URL) { openedFiles.append(url) }
}

private final class FakeConfigure: ConfigureCloudSharingUseCase {
    // MARK: - Public Variables

    var error: Error?

    // MARK: - Constructors

    init(log: @escaping (String) -> Void) {
        self.log = log
    }

    // MARK: - Public Methods

    func execute(folderURL: URL, fileName: String) async throws { log(fileName) }
    func execute(folderURL: URL) async throws {
        if let error { throw error }
        log(folderURL.lastPathComponent)
    }

    // MARK: - Private Variables

    private let log: (String) -> Void
}
