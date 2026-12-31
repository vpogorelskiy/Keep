import AppLock
import XCTest

final class BiometricPromptResultTests: XCTestCase {
    func testADismissedPromptIsACancel() {
        for code in [3, 5, 10, 13] {
            XCTAssertEqual(DeviceAuthenticationResult(biometricPromptError: code), .cancelled, "\(code)")
        }
    }

    func testOnlyAMissingScreenLockIsUnavailable() {
        XCTAssertEqual(DeviceAuthenticationResult(biometricPromptError: 14), .unavailable)
    }

    /// Too many attempts (7, 9), no sensor (1, 12), nothing enrolled (11), an update needed (15) and codes from the future
    /// say nothing about the owner: they never unlock and never turn App lock off.
    func testEveryOtherErrorIsAFailure() {
        for code in [-1, 0, 1, 2, 4, 7, 8, 9, 11, 12, 15, 99] {
            XCTAssertEqual(DeviceAuthenticationResult(biometricPromptError: code), .failed(code: code))
        }
    }
}
