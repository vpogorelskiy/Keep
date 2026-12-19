import AppLockApi
import XCTest

final class AppLockSettingsTests: XCTestCase {
    func testOnWithoutAPasscodeReadsAsOff() {
        let settings = AppLockSettings(isEnabled: true, delay: .oneMinute, availability: .unavailable)

        XCTAssertFalse(settings.isEnabled)
        XCTAssertEqual(settings.delay, .oneMinute)
    }

    func testOnWithAWayToUnlockStaysOn() {
        XCTAssertTrue(AppLockSettings(isEnabled: true, delay: .immediately, availability: .available(.passcode)).isEnabled)
    }

    func testOffIsOffAndUnavailable() {
        XCTAssertFalse(AppLockSettings.off.isEnabled)
        XCTAssertEqual(AppLockSettings.off.availability, .unavailable)
    }
}
