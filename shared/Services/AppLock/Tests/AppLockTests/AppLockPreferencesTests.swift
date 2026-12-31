@testable import AppLock
import AppLockApi
import XCTest

final class AppLockPreferencesTests: XCTestCase {
    func testDefaultsAreOffAndImmediately() {
        let storage = InMemoryUserDefaultsStorage()

        XCTAssertFalse(storage.appLockEnabled)
        XCTAssertEqual(storage.appLockDelay, .immediately)
    }

    func testValuesRoundTrip() {
        let storage = InMemoryUserDefaultsStorage()

        storage.appLockEnabled = true
        XCTAssertTrue(storage.appLockEnabled)
        for delay in AppLockDelay.allCases {
            storage.appLockDelay = delay
            XCTAssertEqual(storage.appLockDelay, delay)
        }
    }

    /// An unknown stored value falls back to the strictest delay, never to a looser one.
    func testUnknownDelayReadsAsImmediately() {
        let storage = InMemoryUserDefaultsStorage()
        storage.set("bogus", forKey: AppLockPreferenceKey.delay.rawValue)

        XCTAssertEqual(storage.appLockDelay, .immediately)
    }

    /// `UITestLaunchConfigurator` (CoreUI, which can't import AppLock) clears these keys by name.
    func testKeyNamesMatchTheUITestReset() {
        XCTAssertEqual(AppLockPreferenceKey.enabled.rawValue, "appLock.enabled")
        XCTAssertEqual(AppLockPreferenceKey.delay.rawValue, "appLock.delay")
    }
}
