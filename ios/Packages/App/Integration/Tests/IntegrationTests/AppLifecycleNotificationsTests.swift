import Combine
import UIKit
import XCTest
@testable import Integration

/// The triggers of Recurring's generator and reminders: without them, due occurrences and reminders would
/// silently stop updating when the app comes back.
final class AppLifecycleNotificationsTests: XCTestCase {
    func testWillEnterForeground_emitsOnlyForItsNotification() {
        let center = NotificationCenter()
        var count = 0
        let subscription = AppLifecycleNotifications(center: center).willEnterForeground.sink { count += 1 }

        center.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        center.post(name: UIApplication.significantTimeChangeNotification, object: nil)

        XCTAssertEqual(count, 1)
        subscription.cancel()
    }

    func testSignificantTimeChange_emitsOnlyForItsNotification() {
        let center = NotificationCenter()
        var count = 0
        let subscription = AppLifecycleNotifications(center: center).significantTimeChange.sink { count += 1 }

        center.post(name: UIApplication.significantTimeChangeNotification, object: nil)
        center.post(name: UIApplication.willEnterForegroundNotification, object: nil)

        XCTAssertEqual(count, 1)
        subscription.cancel()
    }
}
