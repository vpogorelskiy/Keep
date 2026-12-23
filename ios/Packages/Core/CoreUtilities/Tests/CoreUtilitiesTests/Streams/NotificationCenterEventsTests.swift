import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class NotificationCenterEventsTests: XCTestCase {
    // MARK: - Tests

    func testAPostBeforeTheReaderStartsIsKept() async {
        let center = NotificationCenter()
        let stream = center.events(named: Self.name)

        center.post(name: Self.name, object: nil)
        let reader = StreamRecorder(stream)

        await waitUntil { reader.values.count == 1 }
        reader.stop()
    }

    func testOtherNotificationsAreIgnored() async throws {
        let center = NotificationCenter()
        let reader = StreamRecorder(center.events(named: Self.name))

        center.post(name: Notification.Name("other"), object: nil)
        // Nothing to wait for: give a wrong event the time to arrive.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertTrue(reader.values.isEmpty)
        reader.stop()
    }

    func testCancellingTheReaderRemovesTheObserver() async {
        let center = RemovalRecordingCenter()
        let reader = StreamRecorder(center.events(named: Self.name))

        reader.stop()

        await waitUntil { reader.hasFinished && center.removalCount == 1 }
    }

    // MARK: - Private Variables

    private static let name = Notification.Name("NotificationCenterEventsTests")
}

// MARK: - Doubles

private final class RemovalRecordingCenter: NotificationCenter, @unchecked Sendable {
    var removalCount: Int { lock.withLock { count } }

    override func removeObserver(_ observer: Any) {
        lock.withLock { count += 1 }
        super.removeObserver(observer)
    }

    private let lock = NSLock()
    private var count = 0
}
