import CoreUtilities
import os
import XCTest
@testable import Integration

final class OSLogBackendTests: XCTestCase {
    func testSubsystemIsTheBundleIdentifier() {
        XCTAssertEqual(OSLogBackend.subsystem(bundleIdentifier: "com.example.app"), "com.example.app")
    }

    func testSubsystemWithoutABundleIdentifier_IsTheFallback() {
        XCTAssertEqual(OSLogBackend.subsystem(bundleIdentifier: nil), "keep")
    }

    func testLevels_MapToTheUnifiedLogTypes() {
        XCTAssertEqual(OSLogBackend.type(for: .debug), .debug)
        XCTAssertEqual(OSLogBackend.type(for: .info), .info)
        XCTAssertEqual(OSLogBackend.type(for: .warning), .default)
        XCTAssertEqual(OSLogBackend.type(for: .error), .error)
    }

    func testWrite_DoesNotCrashForEveryLevel() {
        let backend = OSLogBackend(bundleIdentifier: "com.example.test")

        for level in [LogLevel.debug, .info, .warning, .error] {
            backend.write("a line with %@ and \u{1F4A1}", level: level)
        }
    }
}
