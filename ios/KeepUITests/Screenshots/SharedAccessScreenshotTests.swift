import CoreUI
import XCTest

/// Shared access sheets and screen states, frozen with `--ui-shared-access-case`. Names match the
/// Penpot page "Shared Access".
final class SharedAccessScreenshotTests: BaseScreenshotTest {
    // MARK: - Incoming files

    func test_join() { sheet("join", capturing: "Join") }
    func test_joinNoOwner() { sheet("joinNoOwner", capturing: "Join — No Owner Name") }
    func test_useOnThisIPhone() { sheet("useOnThisIPhone", capturing: "Use on This iPhone") }
    func test_useThisFile() { sheet("useThisFile", capturing: "Use This File") }
    func test_switch() { sheet("switchSpace", capturing: "Switch") }
    func test_openCopy() { sheet("openCopy", capturing: "Open a Copy") }
    func test_openCopySharingOn() { sheet("openCopySharingOn", capturing: "Open a Copy — Sharing On") }
    func test_viewOnlyShare() { sheet("viewOnlyShare", capturing: "View Only Share") }
    func test_downloading() { sheet("downloading", capturing: "Downloading", identifier: UITestIdentifiers.IncomingFile.secondary) }
    func test_couldntOpen() { sheet("couldntOpen", capturing: "Couldn't Open") }
    func test_updateRequired() { sheet("updateRequired", capturing: "Update Required") }

    // MARK: - Shared access screen

    func test_notSetUp() {
        screen(nil, capturing: "Not Set Up", waitingFor: UITestIdentifiers.SharedAccess.shareSpace)
    }

    func test_activeOwner() {
        screen("activeOwner", capturing: "Active — Owner", waitingFor: UITestIdentifiers.SharedAccess.statusCard)
    }

    func test_activeParticipant() {
        screen("activeParticipant", capturing: "Active — Participant", waitingFor: UITestIdentifiers.SharedAccess.statusCard)
    }

    func test_activeNotShared() {
        screen("activeNotShared", capturing: "Active — Not Shared", waitingFor: UITestIdentifiers.SharedAccess.statusCard)
    }

    func test_activeOffline() {
        screen("activeOffline", capturing: "Active — Offline", waitingFor: UITestIdentifiers.SharedAccess.statusCard)
    }

    func test_shareSpace() {
        screen(nil, capturing: nil, waitingFor: UITestIdentifiers.SharedAccess.shareSpace)
        app.descendants(matching: .any)[UITestIdentifiers.SharedAccess.shareSpace].firstMatch.tap()
        _ = waitFor(UITestIdentifiers.SharedAccess.spaceNameField)
        capture("Share Space")
    }

    func test_leaveOwner() {
        screen("activeOwner", capturing: nil, waitingFor: UITestIdentifiers.SharedAccess.leave)
        app.descendants(matching: .any)[UITestIdentifiers.SharedAccess.leave].firstMatch.tap()
        _ = waitFor(UITestIdentifiers.SharedAccess.confirmStop)
        capture("Leave Shared Space — Owner")
    }

    func test_leave() {
        screen("activeParticipant", capturing: nil, waitingFor: UITestIdentifiers.SharedAccess.leave)
        app.descendants(matching: .any)[UITestIdentifiers.SharedAccess.leave].firstMatch.tap()
        _ = waitFor(UITestIdentifiers.SharedAccess.confirmStop)
        capture("Leave Shared Space")
    }
}

// MARK: - Private Methods

private extension SharedAccessScreenshotTests {
    func sheet(
        _ previewCase: String,
        capturing state: String,
        identifier: String = UITestIdentifiers.IncomingFile.primary
    ) {
        launch(extraArguments: [AppLaunchArguments.sharedAccessCase, previewCase])
        _ = waitFor(identifier, timeout: 20)
        capture(state)
    }

    func screen(_ previewCase: String?, capturing state: String?, waitingFor identifier: String) {
        launch(extraArguments: previewCase.map { [AppLaunchArguments.sharedAccessCase, $0] } ?? [])
        openSettingsDestination(UITestIdentifiers.Settings.sharingRow)
        _ = waitFor(identifier, timeout: 15)
        if let state { capture(state) }
    }
}
