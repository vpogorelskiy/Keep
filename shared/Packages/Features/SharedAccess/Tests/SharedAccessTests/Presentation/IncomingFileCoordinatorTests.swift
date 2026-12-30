import Analytics
@testable import SharedAccess
import Foundation
import SettingsApi
import SharedAccessApi
import StorageApi
import TestSupport
import XCTest

/// Timing and actions of the incoming-file flow. Classification itself: `IncomingFileClassifierTests`.
@MainActor
final class IncomingFileCoordinatorTests: XCTestCase {
    private var deps: FakeDeps!
    private var sut: IncomingFileCoordinator!

    override func setUp() async throws {
        try await super.setUp()
        deps = FakeDeps()
        sut = IncomingFileCoordinator(deps: deps)
    }

    func testSharedFile_ShowsTheJoinSheet() async {
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant)

        sut.handle(url: url("Family"))

        await waitUntil { self.sut.state == .decision(.join(self.space("Family"), impact: self.deps.local)) }
    }

    func testTheLinkedFile_ShowsNoSheet_ToastsAndSyncs() async {
        deps.inspector.results[url("Family")] = facts("Family", isActiveFile: true, isShared: true)

        sut.handle(url: url("Family"))

        await waitUntil { self.sut.pendingUpToDateSpaceName == "Family" && self.deps.syncCount == 1 }
        XCTAssertNil(sut.state)

        // The tab view takes the name once it has shown the toast.
        sut.clearPendingUpToDateSpaceName()
        XCTAssertNil(sut.pendingUpToDateSpaceName)
    }

    func testADocumentOfAnotherApp_ShowsTheJoinSheetWithItsReportedName() async throws {
        deps.storage = .pickedFile
        let document = try XCTUnwrap(URL(string: "content://documents/42"))
        deps.inspector.results[document] = facts("Family", url: document, isShared: true)

        sut.handle(url: document)

        await waitUntil {
            guard case .decision(.join(let space, _))? = self.sut.state else { return false }
            return space.name == "Family" && space.url == document
        }
    }

    /// The address of such a document isn't a name to show in the sheet.
    func testADocumentOfAnotherAppThatCantBeRead_ShowsWhyInTheAlert() async throws {
        deps.storage = .pickedFile
        let document = try XCTUnwrap(URL(string: "content://documents/42"))
        deps.inspector.errors[document] = .accessDenied

        sut.handle(url: document)

        await waitUntil { self.sut.openError == .accessDenied }
        XCTAssertNil(sut.state)
    }

    func testAWebAddress_IsIgnored() throws {
        sut.handle(url: try XCTUnwrap(URL(string: "https://example.com/Family.keep")))

        XCTAssertNil(sut.inspectionTask)
    }

    /// The tab view follows the sheet and the toast, and the app root the error, through observation.
    func testAFile_InvalidatesWhatReadTheSheetState() async {
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant)
        let invalidated = invalidation(of: "isActive") { _ = sut.isActive }

        sut.handle(url: url("Family"))

        await fulfillment(of: [invalidated], timeout: 2)
    }

    func testTheLinkedFile_InvalidatesWhatReadThePendingToast() async {
        deps.inspector.results[url("Family")] = facts("Family", isActiveFile: true, isShared: true)
        let invalidated = invalidation(of: "pendingUpToDateSpaceName") { _ = sut.pendingUpToDateSpaceName }

        sut.handle(url: url("Family"))

        await fulfillment(of: [invalidated], timeout: 2)
    }

    func testFailedOpen_InvalidatesWhatReadTheError() async {
        deps.openShared.error = DocumentOpenError.accessDenied
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant)
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }
        let invalidated = invalidation(of: "openError") { _ = sut.openError }

        sut.perform(.confirm)

        await fulfillment(of: [invalidated], timeout: 2)
    }

    func testSeveralFiles_TheLastOneWins() async {
        deps.inspector.blocked.insert(url("First"))
        deps.inspector.results[url("First")] = facts("First")
        deps.inspector.results[url("Second")] = facts("Second")

        sut.handle(url: url("First"))
        sut.handle(url: url("Second"))
        deps.inspector.release(url("First"))

        await waitUntil { self.sut.state == .decision(.copy(self.space("Second"), impact: self.deps.local, leavesSharedSpace: nil)) }
        // The cancelled inspection of the first file has finished: it must not have replaced the second.
        await waitUntil { self.deps.inspector.finished.contains(self.url("First")) }
        XCTAssertEqual(sut.state, .decision(.copy(space("Second"), impact: deps.local, leavesSharedSpace: nil)))
    }

    func testFileStillDownloading_ShowsDownloading() async {
        deps.inspector.blocked.insert(url("Family"))
        deps.inspector.downloads.insert(url("Family"))
        deps.inspector.results[url("Family")] = facts("Family")

        sut.handle(url: url("Family"))

        await waitUntil { self.sut.state == .downloading(spaceName: "Family") }
        sut.perform(.dismiss)
        XCTAssertNil(sut.state)
    }

    func testDownloadFinishes_ShowsTheDecisionAndStaysThere() async {
        deps.inspector.downloads.insert(url("Family"))
        deps.inspector.results[url("Family")] = facts("Family")

        sut.handle(url: url("Family"))

        await waitUntil { self.sut.state == .decision(.copy(self.space("Family"), impact: self.deps.local, leavesSharedSpace: nil)) }
        await sut.inspectionTask?.value
        // Let the main-actor hop from the download callback run; it must not bring Downloading back.
        await Task.yield()
        XCTAssertEqual(sut.state, .decision(.copy(space("Family"), impact: deps.local, leavesSharedSpace: nil)))
    }

    func testFileThatCantBeReached_ShowsCouldntOpen() async {
        deps.inspector.errors[url("Gone")] = .missing

        sut.handle(url: url("Gone"))

        await waitUntil { self.sut.state == .decision(.unreadable(spaceName: "Gone")) }
        XCTAssertEqual(deps.recorder.metadata, [["layer": "presentation", "operation": "read"]])
    }

    func testJoin_OpensTheSharedFileAndClosesTheSheet() async {
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant)
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }

        sut.perform(.confirm)

        XCTAssertNil(sut.state)
        await waitUntil { self.deps.openShared.urls == [self.url("Family")] }
        XCTAssertTrue(deps.openCopy.urls.isEmpty)
    }

    func testUseThisFile_ThenOffersToInvitePeople() async {
        deps.inspector.results[url("Family")] = facts("Family", isInICloud: true)
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }

        sut.perform(.confirm)

        await waitUntil { self.sut.state == .inviteOffer(spaceName: "Family", fileURL: self.url("Family")) }
        XCTAssertEqual(deps.openShared.urls, [url("Family")])
    }

    func testReplaceWithCopy_OpensACopy() async {
        deps.inspector.results[url("Family")] = facts("Family")
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }

        sut.perform(.confirm)

        await waitUntil { self.deps.openCopy.urls == [self.url("Family")] }
        XCTAssertTrue(deps.openShared.urls.isEmpty)
    }

    func testViewOnlyShare_OpenACopy_OpensACopy() async {
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant, permission: .viewOnly)
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }

        sut.perform(.openCopy)

        await waitUntil { self.deps.openCopy.urls == [self.url("Family")] }
        XCTAssertTrue(deps.openShared.urls.isEmpty)
    }

    func testFailedOpen_ShowsTheError() async {
        deps.openShared.error = DocumentOpenError.accessDenied
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant)
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }

        sut.perform(.confirm)

        await waitUntil { self.sut.openError == .accessDenied }
        XCTAssertEqual(deps.recorder.metadata, [["layer": "presentation", "operation": "open"]])
        sut.clearOpenError()
        XCTAssertNil(sut.openError)
    }

    func testCancelledOpen_IsNotAnError() async {
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant)
        for (index, error) in ([DocumentOpenError.cancelled, CancellationError()] as [Error]).enumerated() {
            deps.openShared.error = error
            sut.handle(url: url("Family"))
            await waitUntil { self.sut.state != nil }

            sut.perform(.confirm)

            await sut.openTask?.value
            XCTAssertEqual(deps.openShared.urls.count, index + 1)
            XCTAssertNil(sut.openError)
            XCTAssertTrue(deps.recorder.metadata.isEmpty)
        }
    }

    func testFailedCopy_ShowsTheError() async {
        deps.openCopy.error = DocumentOpenError.unreadable(description: "bad")
        deps.inspector.results[url("Family")] = facts("Family")
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }

        sut.perform(.confirm)

        await sut.openTask?.value
        XCTAssertEqual(sut.openError, .unreadable(description: "bad"))
    }

    func testDismissInviteOffer_ClosesIt() async {
        deps.inspector.results[url("Family")] = facts("Family", isInICloud: true)
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }
        sut.perform(.confirm)
        await waitUntil { self.sut.state == .inviteOffer(spaceName: "Family", fileURL: self.url("Family")) }

        sut.perform(.dismiss)

        XCTAssertNil(sut.state)
    }

    func testNewerFileArrivesWhileOpening_KeepsItsSheet() async {
        deps.openShared.blocked = true
        deps.inspector.results[url("Family")] = facts("Family", isInICloud: true)
        deps.inspector.results[url("Second")] = facts("Second")
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }
        sut.perform(.confirm)
        await waitUntil { self.deps.openShared.urls.count == 1 }

        sut.handle(url: url("Second"))
        await waitUntil { self.sut.state == .decision(.copy(self.space("Second"), impact: self.deps.local, leavesSharedSpace: nil)) }
        deps.openShared.blocked = false
        await sut.openTask?.value

        // The Invite People offer for the first file must not replace the second file's sheet.
        XCTAssertEqual(sut.state, .decision(.copy(space("Second"), impact: deps.local, leavesSharedSpace: nil)))
    }

    func testSecondOpen_WaitsForTheFirst() async {
        deps.openShared.blocked = true
        deps.inspector.results[url("Family")] = facts("Family", isShared: true, role: .participant)
        deps.inspector.results[url("Second")] = facts("Second")
        sut.handle(url: url("Family"))
        await waitUntil { self.sut.state != nil }
        sut.perform(.confirm)
        await waitUntil { self.deps.openShared.urls.count == 1 }
        sut.handle(url: url("Second"))
        await waitUntil { self.sut.state != nil }

        sut.perform(.confirm)

        // The copy waits for the open still running.
        XCTAssertTrue(deps.openCopy.urls.isEmpty)
        deps.openShared.blocked = false
        await sut.openTask?.value
        XCTAssertEqual(deps.openCopy.urls, [url("Second")])
    }
}

// MARK: - Private Methods

private extension IncomingFileCoordinatorTests {
    func url(_ name: String) -> URL {
        URL(fileURLWithPath: "/tmp/\(name).keep")
    }

    func space(_ name: String) -> IncomingSpace {
        IncomingSpace(url: url(name), name: name, ownerName: nil, modificationDate: nil)
    }

    func facts(
        _ name: String,
        url documentURL: URL? = nil,
        isActiveFile: Bool = false,
        isInICloud: Bool = false,
        isShared: Bool = false,
        role: SharedFileRole? = nil,
        permission: SharedFilePermission? = nil
    ) -> SpaceFileFacts {
        SpaceFileFacts(
            url: documentURL ?? url(name),
            spaceName: name,
            isActiveFile: isActiveFile,
            isInICloud: isInICloud || isShared,
            isShared: isShared,
            role: role,
            ownerName: nil,
            permission: permission,
            modificationDate: nil,
            content: .readable
        )
    }
}

// MARK: - Fakes

@MainActor
private final class FakeDeps: IncomingFileCoordinatorDeps {
    var storage = SharedSpaceStorage.iCloudDrive
    let appStoreURL = URL(fileURLWithPath: "/store")
    let inspector = FakeInspector()
    let openShared = FakeOpen()
    let openCopy = FakeOpen()
    let local = LocalDataImpact(transactions: 3, accounts: 2)
    private(set) var syncCount = 0

    var spaceFileInspector: SpaceFileInspecting { inspector }
    var openSharedFileUseCase: OpenSharedFileUseCase { openShared }
    var openSpaceCopyUseCase: OpenSpaceCopyUseCase { openCopy }
    let recorder = ErrorRecorder()
    var analytics: any AnalyticsService { recorder }

    func localData() async -> LocalDataImpact { local }
    func syncNow() async { syncCount += 1 }
}

private final class FakeOpen: OpenSharedFileUseCase, OpenSpaceCopyUseCase, @unchecked Sendable {
    var urls: [URL] = []
    var error: Error?
    /// While true, `execute` waits.
    var blocked = false

    func execute(url: URL) async throws {
        urls.append(url)
        while blocked {
            try await Task.sleep(for: .milliseconds(5))
        }
        if let error { throw error }
    }
}
