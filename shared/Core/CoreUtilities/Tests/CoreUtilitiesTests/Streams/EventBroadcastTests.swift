import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class EventBroadcastTests: XCTestCase {
    // MARK: - Tests

    func testDeliversEventsSentAfterSubscribing() async {
        let sut = EventBroadcast<Int>()
        sut.send(0)
        let reader = StreamRecorder(sut.events())

        sut.send(1)
        sut.send(2)

        await waitUntil { reader.values == [1, 2] }
        reader.stop()
    }

    func testABusyReaderGetsEveryEventInOrder() async {
        let sut = EventBroadcast<Int>()
        let stream = sut.events()
        for event in 1...50 {
            sut.send(event)
        }

        let reader = StreamRecorder(stream)

        await waitUntil { reader.values == Array(1...50) }
        reader.stop()
    }

    func testEveryReaderGetsEachEvent() async {
        let sut = EventBroadcast<String>()
        let first = StreamRecorder(sut.events())
        let second = StreamRecorder(sut.events())

        sut.send("a")

        await waitUntil { first.values == ["a"] && second.values == ["a"] }
        first.stop()
        second.stop()
    }

    func testCancellingTheReaderEndsItsLoopAndRemovesIt() async {
        let sut = EventBroadcast<Int>()
        let reader = StreamRecorder(sut.events())
        XCTAssertEqual(sut.readerCount, 1)

        reader.stop()

        await waitUntil { reader.hasFinished && sut.readerCount == 0 }
        sut.send(1)
        XCTAssertEqual(reader.values, [])
    }
}
