import os
import XCTest
@testable import CoreUtilities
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

    func testInstall_MakesTheUnifiedLogTheSharedLoggersBackend() {
        OSLogBackend.install()

        XCTAssertTrue(CoreUtilities.Logger.shared.currentBackend() is OSLogBackend)
    }

    /// Reads the source, so it skips in Xcode Cloud, which runs the tests without a checkout.
    func testEveryIntentEntryPoint_InstallsTheBackend() throws {
        try XCTSkipUnless(FileManager.default.fileExists(atPath: Self.intentEntryPointsURL.path))
        let source = try String(contentsOf: Self.intentEntryPointsURL, encoding: .utf8)
        let bodies = source.components(separatedBy: "public static func").dropFirst()

        XCTAssertFalse(bodies.isEmpty)
        for body in bodies {
            let name = body.prefix { $0 != "(" }
            XCTAssertTrue(body.contains("OSLogBackend.install()"), "\(name) does not install the backend")
        }
    }

    private static var intentEntryPointsURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Integration/Intents/IntentEntryPoints.swift")
    }
}
