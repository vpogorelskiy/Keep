import Foundation
import CombineCompat
import TestSupport
import XCTest

@MainActor
final class PublisherUpdatesTests: XCTestCase {
    // MARK: - Tests

    func testDeliversTheValuesInOrderAndFinishesWithThePublisher() async {
        let subject = PassthroughSubject<Int, Never>()
        var iterator = subject.updates().makeAsyncIterator()

        subject.send(1)
        let first = await iterator.next()
        subject.send(2)
        subject.send(completion: .finished)
        let second = await iterator.next()
        let end = await iterator.next()

        XCTAssertEqual(first, 1)
        XCTAssertEqual(second, 2)
        XCTAssertNil(end)
    }

    func testKeepsOnlyTheNewestUnreadValue() async {
        let subject = PassthroughSubject<Int, Never>()
        var iterator = subject.updates().makeAsyncIterator()

        subject.send(1)
        subject.send(2)
        subject.send(3)
        let value = await iterator.next()

        XCTAssertEqual(value, 3)
    }

    func testCancellingTheReaderCancelsTheSubscription() async {
        let cancelled = CancelFlag()
        let subject = PassthroughSubject<Int, Never>()
        let stream = subject
            .handleEvents(receiveCancel: { cancelled.set() })
            .eraseToAnyPublisher()
            .updates()

        let reader = Task {
            for await _ in stream {}
        }
        subject.send(1)
        reader.cancel()

        await waitUntil { cancelled.isSet }
    }
}

private final class CancelFlag: @unchecked Sendable {
    var isSet: Bool {
        lock.withLock { value }
    }

    func set() {
        lock.withLock { value = true }
    }

    private let lock = NSLock()
    private var value = false
}
