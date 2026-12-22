import Combine
import CoreUtilities
import TestSupport
import XCTest
@testable import Integration

@MainActor
final class ConnectivityPublisherTests: XCTestCase {
    func testPublisher_EmitsNothingUntilTheStreamReports_ThenFollowsIt() async {
        let service = FakeConnectivityService()
        let recorder = ValueRecorder()
        let subscription = service.onlinePublisher().sink { recorder.append($0) }
        XCTAssertEqual(recorder.values, [])

        await waitUntil { service.hasSubscriber }
        service.send(false)
        await waitUntil { recorder.values == [false] }
        service.send(true)
        await waitUntil { recorder.values == [false, true] }

        subscription.cancel()
    }

    func testPublisher_DropsRepeatedValues() async {
        let service = FakeConnectivityService()
        let recorder = ValueRecorder()
        let subscription = service.onlinePublisher().sink { recorder.append($0) }
        await waitUntil { service.hasSubscriber }

        service.send(false)
        service.send(false)
        service.send(true)

        await waitUntil { recorder.values.count >= 2 }
        XCTAssertEqual(recorder.values, [false, true])
        subscription.cancel()
    }

    func testALateSubscriber_GetsTheLatestValueAtOnce() async {
        let service = FakeConnectivityService()
        let publisher = service.onlinePublisher()
        let early = ValueRecorder()
        let first = publisher.sink { early.append($0) }
        await waitUntil { service.hasSubscriber }
        service.send(false)
        await waitUntil { early.values == [false] }
        let late = ValueRecorder()

        let second = publisher.sink { late.append($0) }

        XCTAssertEqual(late.values, [false])
        first.cancel()
        second.cancel()
    }

    func testCancellingTheSubscription_EndsTheStream() async {
        let service = FakeConnectivityService()
        let subscription = service.onlinePublisher().sink { _ in }

        subscription.cancel()

        await waitUntil { service.terminations == 1 }
    }

    func testAPublisherNobodySubscribedTo_EndsTheStreamWhenItIsReleased() async {
        let service = FakeConnectivityService()
        var publisher: AnyPublisher<Bool, Never>? = service.onlinePublisher()
        XCTAssertNotNil(publisher)

        publisher = nil

        await waitUntil { service.terminations == 1 }
    }
}

private final class FakeConnectivityService: ConnectivityService, @unchecked Sendable {
    var terminations: Int {
        lock.lock()
        defer { lock.unlock() }
        return terminationCount
    }

    func onlineUpdates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            self.lock.lock()
            self.continuation = continuation
            self.lock.unlock()
            continuation.onTermination = { [weak self] _ in
                self?.lock.lock()
                self?.terminationCount += 1
                self?.lock.unlock()
            }
        }
    }

    var hasSubscriber: Bool {
        lock.lock()
        defer { lock.unlock() }
        return continuation != nil
    }

    func send(_ isOnline: Bool) {
        lock.lock()
        let continuation = continuation
        lock.unlock()
        continuation?.yield(isOnline)
    }

    private let lock = NSLock()
    private var terminationCount = 0
    private var continuation: AsyncStream<Bool>.Continuation?
}

/// The sink runs on whichever thread reads the stream.
private final class ValueRecorder: @unchecked Sendable {
    var values: [Bool] {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    func append(_ value: Bool) {
        lock.lock()
        stored.append(value)
        lock.unlock()
    }

    private let lock = NSLock()
    private var stored: [Bool] = []
}
