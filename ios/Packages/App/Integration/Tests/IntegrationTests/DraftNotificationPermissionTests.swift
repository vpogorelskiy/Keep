import UserNotifications
import XCTest
@testable import Integration

/// The app's two notification permission requests (ADR 0036) also cover the app icon badge (ADR 0069).
@MainActor
final class DraftNotificationPermissionTests: XCTestCase {
    func testQuietRequest_isProvisionalAndIncludesBadges() {
        let options = UserNotificationDraftNotifier.quietAuthorizationOptions

        XCTAssertTrue(options.contains(.provisional))
        XCTAssertTrue(options.contains(.badge))
        XCTAssertTrue(options.contains(.alert))
        XCTAssertTrue(options.contains(.sound))
    }

    func testFullRequest_promptsWithBadges() {
        let options = UserNotificationDraftNotifier.fullAuthorizationOptions

        XCTAssertFalse(options.contains(.provisional))
        XCTAssertTrue(options.contains(.badge))
        XCTAssertTrue(options.contains(.alert))
        XCTAssertTrue(options.contains(.sound))
    }
}
