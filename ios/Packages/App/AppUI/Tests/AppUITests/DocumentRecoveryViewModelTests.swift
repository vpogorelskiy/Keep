import Analytics
import Combine
import SettingsApi
import StorageApi
import TestSupport
import XCTest
@testable import AppUI

@MainActor
final class DocumentRecoveryViewModelTests: XCTestCase {
    private var coordinator: FakeCoordinator!
    private var recovery: FakeDocumentRecovery!
    private var openFile: FakeOpenSharedFile!
    private let newFileSavedPreview = PassthroughSubject<URL, Never>()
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
            newFileSavedPreviewPublisher: newFileSavedPreview.eraseToAnyPublisher()
        ))
    }

    func testFileProblem_Options() {
        coordinator.situation.send(.fileProblem)

        XCTAssertEqual(sut.primaryAction, .tryAgain)
        XCTAssertNil(sut.textAction)
        XCTAssertEqual(sut.cardActions, [.saveToNewFile, .openAnotherFile, .useLocalStorage])
    }

    func testNoSituation_HasNoScreen() {
        coordinator.situation.send(.fileProblem)
        XCTAssertEqual(sut.screen, .fileProblem)

        coordinator.situation.send(nil)

        XCTAssertNil(sut.screen)
    }

    func testTryAgain_Failing_SaysSo() async {
        coordinator.situation.send(.fileProblem)
        coordinator.retryResult = false

        sut.perform(.tryAgain)

        await waitUntil { self.sut.feedback == .stillCantOpen }
        XCTAssertFalse(sut.isRetrying)
    }

    func testTryAgain_Succeeding_ShowsNoFeedback() async {
        coordinator.situation.send(.fileProblem)
        coordinator.retryResult = true

        sut.perform(.tryAgain)

        await waitUntil { self.coordinator.retryCount == 1 && !self.sut.isRetrying }
        XCTAssertNil(sut.feedback)
    }

    func testUseLocal_RebuildsFromThisDevice() async {
        coordinator.situation.send(.fileProblem)

        sut.perform(.useLocalStorage)

        await waitUntil { self.recovery.log == ["useLocal"] && !self.sut.isWorking }
        XCTAssertNil(sut.feedback)
    }

    func testUseLocal_Failing_SaysSoAndKeepsTheScreen() async {
        coordinator.situation.send(.fileProblem)
        recovery.actionError = NSError(domain: "disk", code: 1)

        sut.perform(.useLocalStorage)

        await waitUntil { self.sut.feedback == .actionFailed }
        XCTAssertEqual(sut.screen, .fileProblem)
    }

    func testSaveToNewFile_GoesThroughThePickerAndOffersSharing() async {
        coordinator.situation.send(.fileProblem)

        sut.perform(.saveToNewFile)
        await waitUntil { self.sut.exportFileURL == self.recovery.preparedURL }

        let placed = URL(fileURLWithPath: "/tmp/placed.keep")
        sut.adoptExportedFile(placed)
        // The document becoming available must not close the screen before the follow-up shows.
        coordinator.situation.send(nil)

        await waitUntil { self.sut.screen == .newFileSaved(placed) }
        XCTAssertEqual(sut.primaryAction, .shareFile)
        XCTAssertEqual(sut.textAction, .done)

        sut.perform(.done)

        XCTAssertNil(sut.screen)
    }

    func testOpenPickedFile_UsesTheUseCaseAndCancellingIsNotAFailure() async {
        coordinator.situation.send(.fileProblem)
        openFile.error = DocumentOpenError.cancelled
        let url = URL(fileURLWithPath: "/tmp/other.keep")

        sut.openPickedFile(url)

        await waitUntil { self.openFile.urls == [url] && !self.sut.isWorking }
        XCTAssertNil(sut.feedback)
    }

    func testIncomingFile_AsksFirst_ThenOpensOnConfirm() async {
        coordinator.situation.send(.fileProblem)
        let url = URL(fileURLWithPath: "/tmp/Family space.keep")

        sut.confirmIncomingFile(url)

        XCTAssertEqual(sut.incomingFileURL, url)
        XCTAssertTrue(openFile.urls.isEmpty)
        sut.openIncomingFile()
        XCTAssertNil(sut.incomingFileURL)
        await waitUntil { self.openFile.urls == [url] && !self.sut.isWorking }
    }

    func testIncomingFile_Cancelled_OpensNothing() async {
        coordinator.situation.send(.fileProblem)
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
        coordinator.situation.send(.fileProblem)
        openFile.error = DocumentOpenError.unreadable(description: "bad")

        sut.openPickedFile(URL(fileURLWithPath: "/tmp/other.keep"))

        await waitUntil { self.sut.feedback == .actionFailed }
    }

    func testNewFileSavedPreview_ShowsTheFollowUp() {
        let url = URL(fileURLWithPath: "/tmp/preview.keep")

        newFileSavedPreview.send(url)

        XCTAssertEqual(sut.screen, .newFileSaved(url))
    }

    func testActions_AreIgnoredWhileOneRuns() async {
        coordinator.situation.send(.fileProblem)
        coordinator.retryResult = false

        sut.perform(.tryAgain)
        sut.perform(.tryAgain)
        sut.perform(.useLocalStorage)

        await waitUntil { self.sut.feedback == .stillCantOpen }
        XCTAssertEqual(coordinator.retryCount, 1)
        XCTAssertEqual(recovery.log, [])
    }

    func testAutomaticChecks_PauseWhilePicking() {
        coordinator.situation.send(.fileProblem)

        sut.perform(.openAnotherFile)
        XCTAssertEqual(coordinator.pausedValues.last, true)

        sut.isPickingFile = false
        XCTAssertEqual(coordinator.pausedValues.last, false)
    }
}

// MARK: - Fakes

@MainActor
private struct RecoveryDeps: DocumentRecoveryViewModelDeps {
    let documentOpenCoordinator: any DocumentOpenCoordinating
    let documentRecovery: DocumentRecovering
    let openSharedFileUseCase: OpenSharedFileUseCase
    let analytics: any AnalyticsService
    let previewCase: DocumentRecoveryPreviewCase?
    let newFileSavedPreviewPublisher: AnyPublisher<URL, Never>
}

@MainActor
private final class FakeCoordinator: DocumentOpenCoordinating {
    let situation = CurrentValueSubject<DocumentRecoverySituation?, Never>(nil)
    var retryResult = false
    private(set) var retryCount = 0
    private(set) var pausedValues: [Bool] = []

    var availabilityPublisher: AnyPublisher<DocumentAvailability, Never> { Just(.available).eraseToAnyPublisher() }
    var recoverySituationPublisher: AnyPublisher<DocumentRecoverySituation?, Never> { situation.eraseToAnyPublisher() }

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
