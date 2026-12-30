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

    // Android's Foundation declares `removeObserver` in an extension, so no subclass can count the calls there.
    #if !os(Android)
    func testCancellingTheReaderRemovesTheObserver() async {
        let center = RemovalRecordingCenter()
        let reader = StreamRecorder(center.events(named: Self.name))

        reader.stop()

        await waitUntil { reader.hasFinished && center.removalCount == 1 }
    }
    #endif

    func testValues_ReadsEveryNamedNotificationAndSkipsNil() async {
        let center = NotificationCenter()
        let other = Notification.Name("NotificationCenterEventsTests.other")
        let reader = StreamRecorder(center.values(named: [Self.name, other]) { $0.userInfo?["height"] as? Int })

        center.post(name: Self.name, object: nil, userInfo: ["height": 1])
        await waitUntil { reader.values == [1] }
        center.post(name: Self.name, object: nil)
        center.post(name: other, object: nil, userInfo: ["height": 2])

        await waitUntil { reader.values == [1, 2] }
        reader.stop()
    }

    #if !os(Android)
    func testValues_CancellingTheReaderRemovesEveryObserver() async {
        let center = RemovalRecordingCenter()
        let names = [Self.name, Notification.Name("NotificationCenterEventsTests.other")]
        let reader = StreamRecorder(center.values(named: names) { _ in 0 })

        reader.stop()

        await waitUntil { reader.hasFinished && center.removalCount == 2 }
    }
    #endif

    // MARK: - Private Variables

    private static let name = Notification.Name("NotificationCenterEventsTests")
}

// MARK: - Doubles

#if !os(Android)
private final class RemovalRecordingCenter: NotificationCenter, @unchecked Sendable {
    var removalCount: Int { lock.withLock { count } }

    override func removeObserver(_ observer: Any) {
        lock.withLock { count += 1 }
        super.removeObserver(observer)
    }

    private let lock = NSLock()
    private var count = 0
}
#endif
