import Combine
@testable import Integration
import TestSupport
import XCTest

@MainActor
final class AnyPublisherFollowingTests: XCTestCase {
    // MARK: - Tests

    func testPublishesTheCurrentAndLaterValues() async {
        let source = AsyncStreamStub(1)
        var latest: Int?
        let subscription = AnyPublisher.following { source.makeStream() }
            .receive(on: DispatchQueue.main)
            .sink { latest = $0 }
        defer { subscription.cancel() }
        await waitUntil { latest == 1 }

        source.send(2)

        await waitUntil { latest == 2 }
    }

    func testReadsNothingUntilSubscribedAndStopsWhenCancelled() async {
        let source = AsyncStreamStub(1)
        let publisher = AnyPublisher.following { source.makeStream() }
        XCTAssertEqual(source.activeStreamCount, 0)

        let subscription = publisher.sink { _ in }
        XCTAssertEqual(source.activeStreamCount, 1)
        subscription.cancel()

        await waitUntil { source.activeStreamCount == 0 }
    }
}
