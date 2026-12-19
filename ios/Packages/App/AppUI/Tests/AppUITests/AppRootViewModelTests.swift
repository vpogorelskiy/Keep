import Combine
import IntroGuideApi
import SharedAccessApi
import StorageApi
import XCTest
@testable import AppUI

@MainActor
final class AppRootViewModelTests: XCTestCase {
    private var documentOpen: FakeDocumentOpenCoordinator!
    private var incomingFile: FakeIncomingFileCoordinator!
    private var introGuide: FakeIntroGuideStatus!
    private var sut: AppRootViewModel!

    override func setUp() async throws {
        try await super.setUp()
        documentOpen = FakeDocumentOpenCoordinator()
        incomingFile = FakeIncomingFileCoordinator()
        introGuide = FakeIntroGuideStatus(isPending: true)
        sut = AppRootViewModel(deps: FakeDeps(
            documentOpenCoordinator: documentOpen,
            incomingFileCoordinator: incomingFile,
            introGuideStatus: introGuide
        ))
    }

    // MARK: - Intro guide

    func testIntroGuide_Pending_CoversTheTabs() {
        XCTAssertTrue(sut.isShowingIntroGuide)
    }

    func testIntroGuide_Answered_GoesAway() {
        introGuide.pending.send(false)

        XCTAssertFalse(sut.isShowingIntroGuide)
    }

    func testIntroGuide_NotPendingAtLaunch_NeverShows() {
        let answered = AppRootViewModel(deps: FakeDeps(
            documentOpenCoordinator: documentOpen,
            incomingFileCoordinator: incomingFile,
            introGuideStatus: FakeIntroGuideStatus(isPending: false)
        ))

        XCTAssertFalse(answered.isShowingIntroGuide)
    }

    // MARK: - Error alert

    func testOpenError_FromAnIncomingFile_ShowsAndClears() {
        incomingFile.openError.send(.missing)
        XCTAssertEqual(sut.documentOpenError, .missing)
        XCTAssertTrue(sut.isShowingOpenError)

        sut.isShowingOpenError = false

        XCTAssertNil(sut.documentOpenError)
    }

    func testCancelOpen_ReachesTheCoordinator() {
        sut.cancelOpen()

        XCTAssertEqual(documentOpen.cancelCount, 1)
    }

    // MARK: - Recovery screen

    func testDismissEverythingPresented_ClosesTheIncomingFileAndSheets() {
        sut.handleOpenURL(URL(fileURLWithPath: "/tmp/shared.keep"))
        var dismissals = 0
        let subscription = sut.dismissPresentationsPublisher.sink { dismissals += 1 }

        sut.dismissEverythingPresented()

        XCTAssertEqual(incomingFile.dismissCount, 1)
        XCTAssertEqual(dismissals, 1)
        subscription.cancel()
    }

    // MARK: - Open URL

    func testHandleOpenURL_WhileRecoveryShows_GoesToItsPrompt() {
        let url = URL(fileURLWithPath: "/tmp/shared.keep")

        let route = sut.handleOpenURL(url, isRecoveryShowing: true)

        XCTAssertEqual(route, .recoveryPrompt)
        XCTAssertTrue(incomingFile.handledURLs.isEmpty)
    }

    func testHandleOpenURL_ReachesTheCoordinator() {
        let url = URL(fileURLWithPath: "/tmp/shared.keep")

        let route = sut.handleOpenURL(url, isRecoveryShowing: false)

        XCTAssertEqual(route, .incomingFiles)
        XCTAssertEqual(incomingFile.handledURLs, [url])
    }
}

// MARK: - Fakes

@MainActor
private struct FakeDeps: AppRootViewModelDeps {
    let documentOpenCoordinator: any DocumentOpenCoordinating
    let incomingFileCoordinator: any IncomingFileHandling
    let introGuideStatus: any IntroGuideStatusProviding
}

@MainActor
private final class FakeIntroGuideStatus: IntroGuideStatusProviding {
    let pending: CurrentValueSubject<Bool, Never>

    init(isPending: Bool) {
        pending = CurrentValueSubject(isPending)
    }

    var isPending: Bool { pending.value }
    var isPendingPublisher: AnyPublisher<Bool, Never> { pending.eraseToAnyPublisher() }
}

@MainActor
private final class FakeDocumentOpenCoordinator: DocumentOpenCoordinating {
    let availability = CurrentValueSubject<DocumentAvailability, Never>(.closed)
    private(set) var cancelCount = 0

    var availabilityPublisher: AnyPublisher<DocumentAvailability, Never> { availability.eraseToAnyPublisher() }
    var recoverySituationPublisher: AnyPublisher<DocumentRecoverySituation?, Never> { Just(nil).eraseToAnyPublisher() }

    func start() {}
    func retry() async -> Bool { true }
    func cancelOpen() { cancelCount += 1 }
    func setAutomaticChecksPaused(_ paused: Bool) {}
    func recheckOpenDocument() async {}
}

@MainActor
private final class FakeIncomingFileCoordinator: IncomingFileHandling {
    let openError = CurrentValueSubject<DocumentOpenError?, Never>(nil)
    private(set) var handledURLs: [URL] = []
    private(set) var dismissCount = 0

    var isActive: Bool { false }
    var isActivePublisher: AnyPublisher<Bool, Never> { Just(false).eraseToAnyPublisher() }
    var upToDatePublisher: AnyPublisher<String, Never> { Empty().eraseToAnyPublisher() }
    var openErrorPublisher: AnyPublisher<DocumentOpenError?, Never> { openError.eraseToAnyPublisher() }

    func handle(url: URL) { handledURLs.append(url) }
    func dismiss() { dismissCount += 1 }
    func clearOpenError() { openError.send(nil) }
}
