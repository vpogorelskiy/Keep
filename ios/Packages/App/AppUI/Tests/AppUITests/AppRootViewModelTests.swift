import IntroGuideApi
import SharedAccessApi
import StorageApi
import TestSupport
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
        introGuide.isPending = false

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
        incomingFile.openError = .missing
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

    func testDismissEverythingPresented_ClosesTheIncomingFileAndSheets() async {
        sut.handleOpenURL(URL(fileURLWithPath: "/tmp/shared.keep"))
        var dismissals = 0
        // The root's `.task`, which reads the requests; it is reading long before one is sent.
        let requests = sut.dismissPresentationsRequests()
        let following = Task {
            for await _ in requests {
                dismissals += 1
            }
        }

        sut.dismissEverythingPresented()

        await waitUntil { dismissals == 1 }
        following.cancel()
        XCTAssertEqual(incomingFile.dismissCount, 1)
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
    var isPending: Bool

    init(isPending: Bool) {
        self.isPending = isPending
    }
}

@MainActor
private final class FakeDocumentOpenCoordinator: DocumentOpenCoordinating {
    var availability: DocumentAvailability = .closed
    var recoverySituation: DocumentRecoverySituation?
    private(set) var cancelCount = 0

    func start() {}
    func retry() async -> Bool { true }
    func cancelOpen() { cancelCount += 1 }
    func setAutomaticChecksPaused(_ paused: Bool) {}
    func recheckOpenDocument() async {}
}

@MainActor
private final class FakeIncomingFileCoordinator: IncomingFileHandling {
    var openError: DocumentOpenError?
    private(set) var handledURLs: [URL] = []
    private(set) var dismissCount = 0

    var isActive: Bool { false }
    var pendingUpToDateSpaceName: String? { nil }

    func handle(url: URL) { handledURLs.append(url) }
    func dismiss() { dismissCount += 1 }
    func clearPendingUpToDateSpaceName() {}
    func clearOpenError() { openError = nil }
}
