import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class ValueBroadcastTests: XCTestCase {
    // MARK: - Tests

    func testStartsWithTheCurrentValueThenDeliversLaterOnes() async {
        let sut = ValueBroadcast(1)
        let reader = StreamRecorder(sut.updates())
        await waitUntil { reader.values == [1] }

        sut.send(2)

        await waitUntil { reader.values == [1, 2] }
        XCTAssertEqual(sut.value, 2)
        reader.stop()
    }

    func testANewReaderGetsTheLatestValue() async {
        let sut = ValueBroadcast(1)
        sut.send(2)

        let reader = StreamRecorder(sut.updates())

        await waitUntil { reader.values == [2] }
        reader.stop()
    }

    func testAValueSentBeforeTheFirstReadReplacesTheCurrentOne() async {
        let sut = ValueBroadcast(0)
        let stream = sut.updates()
        sut.send(1)

        let reader = StreamRecorder(stream)

        // The buffer keeps only the newest unread value, so the reader sees 1 whether or not it saw 0.
        await waitUntil { reader.values.last == 1 }
        reader.stop()
    }

    func testReadersRegisteredWhileValuesAreSent_AllEndOnTheLastValue() async {
        let sut = ValueBroadcast(0)
        let lastValue = 5_000
        let sending = Task.detached {
            for value in 1...lastValue {
                sut.send(value)
            }
        }
        var readers: [StreamRecorder<Int>] = []
        for _ in 0..<100 {
            readers.append(StreamRecorder(sut.updates()))
            await Task.yield()
        }
        await sending.value

        // A reader registered between a send and the hand-over of the current value would stop on an older one.
        let registered = readers
        await waitUntil { registered.allSatisfy { $0.values.last == lastValue } }
        registered.forEach { $0.stop() }
    }

    func testABusyReaderKeepsOnlyTheNewestValue() async {
        let sut = ValueBroadcast(0)
        let stream = sut.updates()
        sut.send(1)
        sut.send(2)

        let reader = StreamRecorder(stream)

        await waitUntil { reader.values == [2] }
        reader.stop()
    }

    func testAnUnboundedBufferKeepsEveryValue() async {
        let sut = ValueBroadcast(0, bufferingPolicy: .unbounded)
        let stream = sut.updates()
        sut.send(1)
        sut.send(2)

        let reader = StreamRecorder(stream)

        await waitUntil { reader.values == [0, 1, 2] }
        reader.stop()
    }

    func testCancellingTheReaderEndsItsLoopAndRemovesIt() async {
        let sut = ValueBroadcast(1)
        let reader = StreamRecorder(sut.updates())
        await waitUntil { reader.values == [1] }
        XCTAssertEqual(sut.readerCount, 1)

        reader.stop()

        await waitUntil { reader.hasFinished && sut.readerCount == 0 }
        sut.send(2)
        XCTAssertEqual(reader.values, [1])
    }

    func testEachCallMakesItsOwnStream() async {
        let sut = ValueBroadcast(1)
        let first = StreamRecorder(sut.updates())
        let second = StreamRecorder(sut.updates())
        await waitUntil { first.values == [1] && second.values == [1] }

        first.stop()
        await waitUntil { sut.readerCount == 1 }
        sut.send(2)

        await waitUntil { second.values == [1, 2] }
        second.stop()
    }

    func testSendIfChangedSkipsAnEqualValue() async {
        let sut = ValueBroadcast(1, bufferingPolicy: .unbounded)
        let reader = StreamRecorder(sut.updates())

        sut.sendIfChanged(1)
        sut.sendIfChanged(2)
        sut.sendIfChanged(2)
        sut.sendIfChanged(3)

        await waitUntil { reader.values == [1, 2, 3] }
        reader.stop()
    }
}
