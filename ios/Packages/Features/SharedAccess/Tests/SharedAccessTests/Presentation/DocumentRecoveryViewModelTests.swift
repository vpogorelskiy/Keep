import Analytics
import SettingsApi
@testable import SharedAccess
import SharedAccessApi
import StorageApi
import TestSupport
import XCTest

@MainActor
final class DocumentRecoveryViewModelTests: XCTestCase {
    private var coordinator: FakeCoordinator!
    private var recovery: FakeDocumentRecovery!
    private var openFile: FakeOpenSharedFile!
    private var sut: DocumentRecoveryViewModel!

    override func setUp() async throws {
        try await super.setUp()
        coordinator = FakeCoordinator()
        recovery = FakeDocumentRecovery()
        openFile = FakeOpenSharedFile()
        sut = DocumentRecoveryViewModel(deps: RecoveryDeps(
            documentOpenCoordinator: coordinator,
            documentRecovery: recovery,
            openSharedFileUseCase: openFile,
            analytics: NoOpAnalyticsService(),
            previewCase: nil,
            newFileSavedPreviewURL: nil
        ))
    }

    func testFileProblem_Options() {
        coordinator.recoverySituation = .fileProblem

        XCTAssertEqual(sut.primaryAction, .tryAgain)
        XCTAssertNil(sut.textAction)
        XCTAssertEqual(sut.cardActions, [.saveToNewFile, .openAnotherFile, .useLocalStorage])
    }

    func testNewFileSaved_InAPickedFile_IsSharedInItsOwnApp() {
        let picked = DocumentRecoveryViewModel(deps: RecoveryDeps(
            storage: .pickedFile,
            documentOpenCoordinator: coordinator,
            documentRecovery: recovery,
            openSharedFileUseCase: openFile,
            analytics: NoOpAnalyticsService(),
            previewCase: .newFileSaved,
            newFileSavedPreviewURL: nil
        ))

        XCTAssertEqual(picked.primaryAction, .done)
        XCTAssertNil(picked.textAction)
    }

    /// The picker closes before the new file is written, which can take a while in another app's storage.
    func testSaveToNewFile_InAPickedFile_IsBusyUntilTheFileIsWritten() async {
        coordinator.recoverySituation = .fileProblem
        let picked = DocumentRecoveryViewModel(deps: RecoveryDeps(
            storage: .pickedFile,
            documentOpenCoordinator: coordinator,
            documentRecovery: recovery,
            openSharedFileUseCase: openFile,
            analytics: NoOpAnalyticsService(),
            previewCase: nil,
            newFileSavedPreviewURL: nil
        ))

        picked.perform(.saveToNewFile)
        await waitUntil { picked.exportFileURL == self.recovery.preparedURL && !picked.isWorking }

        XCTAssertTrue(picked.isBusy)
        picked.perform(.useLocalStorage)
        XCTAssertEqual(recovery.log.filter { $0 == "useLocal" }, [])
        let placed = URL(fileURLWithPath: "/tmp/placed.keep")
        picked.adoptExportedFile(placed)
        await waitUntil { picked.screen == .newFileSaved(placed) && !picked.isWorking }
        XCTAssertFalse(picked.isBusy)
    }

    func testIsShowing_FollowsTheScreen() {
        XCTAssertFalse(sut.isShowing)

        coordinator.recoverySituation = .fileProblem

        XCTAssertTrue(sut.isShowing)
    }

    func testNoSituation_HasNoScreen() {
        coordinator.recoverySituation = .fileProblem
        XCTAssertEqual(sut.screen, .fileProblem)

        coordinator.recoverySituation = nil

        XCTAssertNil(sut.screen)
    }

    func testTryAgain_Failing_SaysSo() async {
        coordinator.recoverySituation = .fileProblem
        coordinator.retryResult = false

        sut.perform(.tryAgain)

        await waitUntil { self.sut.feedback == .stillCantOpen }
        XCTAssertFalse(sut.isRetrying)
    }

    func testTryAgain_Succeeding_ShowsNoFeedback() async {
        coordinator.recoverySituation = .fileProblem
        coordinator.retryResult = true

        sut.perform(.tryAgain)

        await waitUntil { self.coordinator.retryCount == 1 && !self.sut.isRetrying }
        XCTAssertNil(sut.feedback)
    }

    func testUseLocal_RebuildsFromThisDevice() async {
        coordinator.recoverySituation = .fileProblem

        sut.perform(.useLocalStorage)

        await waitUntil { self.recovery.log == ["useLocal"] && !self.sut.isWorking }
        XCTAssertNil(sut.feedback)
    }

    func testUseLocal_Failing_SaysSoAndKeepsTheScreen() async {
        coordinator.recoverySituation = .fileProblem
        recovery.actionError = NSError(domain: "disk", code: 1)

        sut.perform(.useLocalStorage)

        await waitUntil { self.sut.feedback == .actionFailed }
        XCTAssertEqual(sut.screen, .fileProblem)
    }

    func testDocumentAvailableWhileAnActionRuns_KeepsTheScreenUntilItEnds() async {
        coordinator.recoverySituation = .fileProblem

        sut.perform(.useLocalStorage)
        coordinator.recoverySituation = nil

        XCTAssertEqual(sut.screen, .fileProblem)
        await waitUntil { !self.sut.isWorking }
        XCTAssertNil(sut.screen)
    }

    func testClosedScreen_ForgetsItsFeedback() async {
        coordinator.recoverySituation = .fileProblem
        recovery.actionError = NSError(domain: "disk", code: 1)
        sut.perform(.useLocalStorage)
        await waitUntil { self.sut.feedback == .actionFailed }

        coordinator.recoverySituation = nil
        sut.screenClosed()
        coordinator.recoverySituation = .fileProblem

        XCTAssertNil(sut.feedback)
    }

    func testSaveToNewFile_GoesThroughThePickerAndOffersSharing() async {
        coordinator.recoverySituation = .fileProblem

        sut.perform(.saveToNewFile)
        await waitUntil { self.sut.exportFileURL == self.recovery.preparedURL }

        let placed = URL(fileURLWithPath: "/tmp/placed.keep")
        sut.adoptExportedFile(placed)
        // The document becoming available must not close the screen before the follow-up shows.
        coordinator.recoverySituation = nil

        await waitUntil { self.sut.screen == .newFileSaved(placed) }
        XCTAssertEqual(sut.primaryAction, .shareFile)
        XCTAssertEqual(sut.textAction, .done)

        sut.perform(.done)

        XCTAssertNil(sut.screen)
    }

    func testOpenPickedFile_UsesTheUseCaseAndCancellingIsNotAFailure() async {
        coordinator.recoverySituation = .fileProblem
        openFile.error = DocumentOpenError.cancelled
        let url = URL(fileURLWithPath: "/tmp/other.keep")

        sut.openPickedFile(url)

        await waitUntil { self.openFile.urls == [url] && !self.sut.isWorking }
        XCTAssertNil(sut.feedback)
    }

    func testIncomingFile_AsksFirst_ThenOpensOnConfirm() async {
        coordinator.recoverySituation = .fileProblem
        let url = URL(fileURLWithPath: "/tmp/Family space.keep")

        sut.confirmIncomingFile(url)

        XCTAssertEqual(sut.incomingFileURL, url)
        XCTAssertTrue(openFile.urls.isEmpty)
        sut.openIncomingFile()
        XCTAssertNil(sut.incomingFileURL)
        await waitUntil { self.openFile.urls == [url] && !self.sut.isWorking }
    }

    func testIncomingFile_Cancelled_OpensNothing() async {
        coordinator.recoverySituation = .fileProblem
        sut.confirmIncomingFile(URL(fileURLWithPath: "/tmp/Family space.keep"))

        sut.incomingFileURL = nil
        sut.openIncomingFile()

        XCTAssertTrue(openFile.urls.isEmpty)
    }

    func testIncomingURLThatIsntAFile_IsIgnored() {
        sut.confirmIncomingFile(URL(string: "https://example.com")!)

        XCTAssertNil(sut.incomingFileURL)
    }

    func testOpenPickedFile_Failing_SaysSo() async {
        coordinator.recoverySituation = .fileProblem
        openFile.error = DocumentOpenError.unreadable(description: "bad")

        sut.openPickedFile(URL(fileURLWithPath: "/tmp/other.keep"))

        await waitUntil { self.sut.feedback == .actionFailed }
    }

    func testNewFileSavedPreview_ShowsTheFollowUp() {
        let url = URL(fileURLWithPath: "/tmp/preview.keep")
        let deps = RecoveryDeps(
            documentOpenCoordinator: coordinator,
            documentRecovery: recovery,
            openSharedFileUseCase: openFile,
            analytics: NoOpAnalyticsService(),
            previewCase: nil,
            newFileSavedPreviewURL: url
        )
        let previewSUT = DocumentRecoveryViewModel(deps: deps)

        XCTAssertEqual(previewSUT.screen, .newFileSaved(url))

        previewSUT.perform(.done)

        XCTAssertNil(previewSUT.screen)
        XCTAssertEqual(deps.clearedNewFileSavedPreviews, 1, "Done clears the preview")
    }

    func testActions_AreIgnoredWhileOneRuns() async {
        coordinator.recoverySituation = .fileProblem
        coordinator.retryResult = false

        sut.perform(.tryAgain)
        sut.perform(.tryAgain)
        sut.perform(.useLocalStorage)

        await waitUntil { self.sut.feedback == .stillCantOpen }
        XCTAssertEqual(coordinator.retryCount, 1)
        XCTAssertEqual(recovery.log, [])
    }

    func testAutomaticChecks_PauseWhilePicking() {
        coordinator.recoverySituation = .fileProblem

        sut.perform(.openAnotherFile)
        XCTAssertEqual(coordinator.pausedValues.last, true)

        sut.isPickingFile = false
        XCTAssertEqual(coordinator.pausedValues.last, false)
    }
}

// MARK: - Fakes

@MainActor
private final class RecoveryDeps: DocumentRecoveryViewModelDeps {
    let storage: SharedSpaceStorage
    let documentOpenCoordinator: any DocumentOpenCoordinating
    let documentRecovery: DocumentRecovering
    let openSharedFileUseCase: OpenSharedFileUseCase
    let analytics: any AnalyticsService
    let previewCase: DocumentRecoveryPreviewCase?
    private(set) var newFileSavedPreviewURL: URL?
    private(set) var clearedNewFileSavedPreviews = 0

    init(
        storage: SharedSpaceStorage = .iCloudDrive,
        documentOpenCoordinator: any DocumentOpenCoordinating,
        documentRecovery: DocumentRecovering,
        openSharedFileUseCase: OpenSharedFileUseCase,
        analytics: any AnalyticsService,
        previewCase: DocumentRecoveryPreviewCase?,
        newFileSavedPreviewURL: URL?
    ) {
        self.storage = storage
        self.documentOpenCoordinator = documentOpenCoordinator
        self.documentRecovery = documentRecovery
        self.openSharedFileUseCase = openSharedFileUseCase
        self.analytics = analytics
        self.previewCase = previewCase
        self.newFileSavedPreviewURL = newFileSavedPreviewURL
    }

    func clearNewFileSavedPreview() {
        newFileSavedPreviewURL = nil
        clearedNewFileSavedPreviews += 1
    }
}

@MainActor
private final class FakeCoordinator: DocumentOpenCoordinating {
    var availability: DocumentAvailability { .available }
    var recoverySituation: DocumentRecoverySituation?
    var retryResult = false
    private(set) var retryCount = 0
    private(set) var pausedValues: [Bool] = []

    func start() {}
    func retry() async -> Bool {
        retryCount += 1
        return retryResult
    }
    func cancelOpen() {}
    func setAutomaticChecksPaused(_ paused: Bool) { pausedValues.append(paused) }
    func recheckOpenDocument() async {}
}

private final class FakeOpenSharedFile: OpenSharedFileUseCase {
    var error: Error?
    private(set) var urls: [URL] = []

    func execute(url: URL) async throws {
        urls.append(url)
        if let error { throw error }
    }
}
