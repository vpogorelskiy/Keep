import CoreUI
import XCTest

/// App lock (Penpot "Navigation & Settings": "Settings — App Lock Off / On / Unavailable", "Require Picker",
/// "App Lock"). Face ID is replaced by `--ui-app-lock`, since the simulator has no passcode.
final class AppLockScreenshotTests: BaseScreenshotTest {
    func test_settingsOff() {
        launch(extraArguments: [AppLaunchArguments.appLock, "available"])
        revealAppLockRow()
        capture("Settings — App Lock Off")
    }

    func test_settingsOn() {
        launch(extraArguments: [AppLaunchArguments.appLock, "available"])
        revealAppLockRow()
        turnAppLockOn()
        capture("Settings — App Lock On")

        tapElement(UITestIdentifiers.Settings.appLockDelayRow)
        _ = waitFor(UITestIdentifiers.Settings.appLockDelayPicker)
        capture("Require Picker")
    }

    func test_settingsUnavailable() {
        launch(extraArguments: [AppLaunchArguments.appLock, "unavailable"])
        revealAppLockRow()
        capture("Settings — App Lock Unavailable")
    }

    func test_locked() {
        launch(extraArguments: [AppLaunchArguments.appLock, "locked"])
        _ = waitFor(UITestIdentifiers.AppLock.unlockButton, timeout: 10)
        capture("App Lock")
    }
}

// MARK: - Private Methods

private extension AppLockScreenshotTests {
    func revealAppLockRow() {
        openSettings()
        revealElement(UITestIdentifiers.Settings.appLockFootnote, in: UITestIdentifiers.Settings.list)
        _ = waitFor(UITestIdentifiers.Settings.appLockToggle)
    }

    func turnAppLockOn() {
        let toggle = app.switches[UITestIdentifiers.Settings.appLockToggle].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.tap()
        _ = waitFor(UITestIdentifiers.Settings.appLockDelayRow)
    }
}
