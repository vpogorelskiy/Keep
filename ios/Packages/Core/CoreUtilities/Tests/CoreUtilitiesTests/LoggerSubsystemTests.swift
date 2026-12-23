@testable import CoreUtilities
import XCTest

final class LoggerSubsystemTests: XCTestCase {
    func testSubsystemIsTheBundleIdentifier() {
        XCTAssertEqual(Logger.subsystem(bundleIdentifier: "com.example.app"), "com.example.app")
    }

    func testSubsystemWithoutABundleIdentifier_IsTheFallback() {
        XCTAssertEqual(Logger.subsystem(bundleIdentifier: nil), "keep")
    }
}
