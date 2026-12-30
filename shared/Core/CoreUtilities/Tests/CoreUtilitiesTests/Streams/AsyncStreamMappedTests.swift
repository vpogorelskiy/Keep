import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class AsyncStreamMappedTests: XCTestCase {
    // MARK: - Tests

    func testMapsTheCurrentValueAndLaterOnes() async {
        let source = ValueBroadcast(1)
        let reader = StreamRecorder(source.updates().mapped { "\($0)" })
        await waitUntil { reader.values == ["1"] }

        source.send(2)

        await waitUntil { reader.values == ["1", "2"] }
        reader.stop()
    }

    func testCancellingTheReaderEndsTheSourceStream() async {
        let source = ValueBroadcast(1)
        let reader = StreamRecorder(source.updates().mapped { $0 })
        await waitUntil { reader.values == [1] }

        reader.stop()

        await waitUntil { reader.hasFinished && source.readerCount == 0 }
    }

    func testFinishesWithTheSource() async {
        let reader = StreamRecorder(AsyncStream.just(1).mapped { $0 + 1 })

        await waitUntil { reader.hasFinished }

        XCTAssertEqual(reader.values, [2])
    }
}
