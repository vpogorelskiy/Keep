import TestSupport
import UIKit
import XCTest
@testable import Integration

/// The triggers of Recurring's generator and reminders: without them, due occurrences and reminders would
/// silently stop updating when the app comes back.
@MainActor
final class AppLifecycleNotificationsTests: XCTestCase {
    func testWillEnterForeground_emitsOnlyForItsNotification() async throws {
        let center = NotificationCenter()
        let reader = StreamRecorder(AppLifecycleNotifications(center: center).willEnterForeground())

        center.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        await waitUntil { reader.values.count == 1 }
        center.post(name: UIApplication.significantTimeChangeNotification, object: nil)
        // Nothing to wait for: give a wrong event the time to arrive.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(reader.values.count, 1)
        reader.stop()
    }

    func testSignificantTimeChange_emitsOnlyForItsNotification() async throws {
        let center = NotificationCenter()
        let reader = StreamRecorder(AppLifecycleNotifications(center: center).significantTimeChanges())

        center.post(name: UIApplication.significantTimeChangeNotification, object: nil)
        await waitUntil { reader.values.count == 1 }
        center.post(name: UIApplication.willEnterForegroundNotification, object: nil)
        // Nothing to wait for: give a wrong event the time to arrive.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(reader.values.count, 1)
        reader.stop()
    }
}
