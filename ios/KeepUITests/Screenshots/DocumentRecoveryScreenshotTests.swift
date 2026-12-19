import CoreUI
import XCTest

/// Recovery screen states, frozen with `--ui-recovery-case`. Names match the Penpot page "Space Recovery".
final class DocumentRecoveryScreenshotTests: BaseScreenshotTest {
    func test_fileProblem() {
        open("fileProblem", capturing: "File Problem")
    }

    func test_stillCantOpen() {
        open("stillCantOpen", capturing: "Still Can't Open")
    }

    func test_tryingAgain() {
        open("tryingAgain", capturing: "Trying Again")
    }

    func test_newFileSaved() {
        open("newFileSaved", capturing: "New File Saved")
    }
}

// MARK: - Private Methods

private extension DocumentRecoveryScreenshotTests {
    func open(_ recoveryCase: String, capturing state: String) {
        launch(extraArguments: [AppLaunchArguments.recoveryCase, recoveryCase])
        _ = waitFor(UITestIdentifiers.DocumentRecovery.screen, timeout: 15)
        capture(state)
    }
}
