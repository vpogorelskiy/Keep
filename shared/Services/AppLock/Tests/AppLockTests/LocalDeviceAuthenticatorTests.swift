#if os(iOS)
@testable import AppLock
import AppLockApi
import LocalAuthentication
import XCTest

/// Only "no passcode" may make App lock unavailable; any other failure to check is "don't know".
final class LocalDeviceAuthenticatorTests: XCTestCase {
    func testNoPasscodeIsUnavailable() {
        let error = NSError(domain: LAErrorDomain, code: LAError.Code.passcodeNotSet.rawValue)

        XCTAssertEqual(LocalDeviceAuthenticator.availability(whenCanEvaluateFailedWith: error), .unavailable)
    }

    func testOtherLocalAuthenticationErrorsAreUnknown() {
        for code in [LAError.Code.notInteractive, .invalidContext, .biometryLockout] {
            let error = NSError(domain: LAErrorDomain, code: code.rawValue)

            XCTAssertNil(LocalDeviceAuthenticator.availability(whenCanEvaluateFailedWith: error), "\(code)")
        }
    }

    func testMissingOrForeignErrorIsUnknown() {
        let foreign = NSError(domain: NSCocoaErrorDomain, code: LAError.Code.passcodeNotSet.rawValue)

        XCTAssertNil(LocalDeviceAuthenticator.availability(whenCanEvaluateFailedWith: nil))
        XCTAssertNil(LocalDeviceAuthenticator.availability(whenCanEvaluateFailedWith: foreign))
    }
}
#endif
