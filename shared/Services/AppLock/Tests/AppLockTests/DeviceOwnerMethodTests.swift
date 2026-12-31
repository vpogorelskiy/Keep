import AppLock
import AppLockApi
import XCTest

final class DeviceOwnerMethodTests: XCTestCase {
    func testEveryMethodOfTheAndroidApp() {
        XCTAssertEqual(AppLockAvailability(deviceOwnerMethod: "none"), .unavailable)
        XCTAssertEqual(AppLockAvailability(deviceOwnerMethod: "screenLock"), .available(.passcode))
        XCTAssertEqual(AppLockAvailability(deviceOwnerMethod: "fingerprint"), .available(.fingerprint))
        XCTAssertEqual(AppLockAvailability(deviceOwnerMethod: "face"), .available(.face))
        XCTAssertEqual(AppLockAvailability(deviceOwnerMethod: "biometrics"), .available(.biometrics))
    }

    /// "Unavailable" would turn App lock off.
    func testAnythingElseIsUnknown() {
        for text in ["", "None", "No keyguard service", "Failed: java.lang.SecurityException"] {
            XCTAssertNil(AppLockAvailability(deviceOwnerMethod: text), text)
        }
    }
}
