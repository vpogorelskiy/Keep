import Combine
import CoreUtilities
import TestSupport
import XCTest
@testable import Integration

@MainActor
final class ConnectivityPublisherTests: XCTestCase {
    func testPublisher_StartsOnlineThenFollowsTheStream() async {
        let service = FakeConnectivityService()
        var values: [Bool] = []
        let subscription = service.onlinePublisher().sink { values.append($0) }
        XCTAssertEqual(values, [true])

        service.send(false)
        await waitUntil { values == [true, false] }
        service.send(true)
        await waitUntil { values == [true, false, true] }

        subscription.cancel()
    }

    func testPublisher_DropsRepeatedValues() async {
        let service = FakeConnectivityService()
        var values: [Bool] = []
        let subscription = service.onlinePublisher().sink { values.append($0) }

        service.send(false)
        service.send(false)
        service.send(true)

        await waitUntil { values.count >= 3 }
        XCTAssertEqual(values, [true, false, true])
        subscription.cancel()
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
            self.continuation = continuation
            continuation.onTermination = { [weak self] _ in
                self?.lock.lock()
                self?.terminationCount += 1
                self?.lock.unlock()
            }
        }
    }

    func send(_ isOnline: Bool) {
        continuation?.yield(isOnline)
    }

    private let lock = NSLock()
    private var terminationCount = 0
    private var continuation: AsyncStream<Bool>.Continuation?
}
