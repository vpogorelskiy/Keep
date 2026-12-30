import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class AsyncStreamChangesTests: XCTestCase {
    func testSkipsTheFirstValueAndEqualRepeats() async {
        let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
        [1, 1, 2, 2, 1].forEach { continuation.yield($0) }
        continuation.finish()
        var changes = 0

        await stream.forEachChange { changes += 1 }

        XCTAssertEqual(changes, 2, "1 → 2 and 2 → 1")
    }

    func testCancellingTheReaderEndsTheStream() async {
        let source = AsyncStreamStub(1)
        let stream = source.makeStream()
        let reading = Task { await stream.forEachChange {} }

        reading.cancel()

        await waitUntil { source.activeStreamCount == 0 }
    }
}
