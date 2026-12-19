import Analytics
@testable import Keep
import XCTest

/// Without a readable Firebase config (Debug from a fresh clone, Xcode Cloud; ADR 0070) consent changes
/// nothing: Firebase stays unconfigured and events go nowhere, instead of `FirebaseApp.configure` crashing.
final class FirebaseAnalyticsServiceTests: XCTestCase {
    func testWithoutConfigFileConsentLeavesFirebaseUnconfigured() {
        let service = FirebaseAnalyticsService(configFile: nil)

        service.setCollectionEnabled(true)
        service.track(AnalyticsEvent(name: "test_event", parameters: [:]))
        service.recordError(Constants.error, metadata: [:])

        XCTAssertFalse(service.isConfigured)
    }

    func testUnreadableConfigFileLeavesFirebaseUnconfigured() throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("plist")
        try Data("not a plist".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let service = FirebaseAnalyticsService(configFile: file)

        service.setCollectionEnabled(true)

        XCTAssertFalse(service.isConfigured)
    }

    func testMissingConfigFileLeavesFirebaseUnconfigured() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("missing-\(UUID().uuidString).plist")
        let service = FirebaseAnalyticsService(configFile: file)

        service.setCollectionEnabled(true)

        XCTAssertFalse(service.isConfigured)
    }

    // MARK: - Constants

    private enum Constants {
        static let error = NSError(domain: "FirebaseAnalyticsServiceTests", code: 1)
    }
}
