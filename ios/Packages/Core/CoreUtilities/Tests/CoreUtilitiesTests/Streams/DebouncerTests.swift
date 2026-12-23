import CoreUtilities
import TestSupport
import XCTest

@MainActor
final class DebouncerTests: XCTestCase {
    func testABurstRunsTheActionOnce() async throws {
        var runs = 0
        let sut = Debouncer(delay: .milliseconds(50)) { runs += 1 }

        sut.trigger()
        sut.trigger()
        sut.trigger()

        await waitUntil { runs == 1 }
        // Nothing to wait for: give the replaced triggers time to run if they were going to.
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(runs, 1)
    }

    func testATriggerAfterTheActionRunsItAgain() async {
        var runs = 0
        let sut = Debouncer(delay: .milliseconds(10)) { runs += 1 }
        sut.trigger()
        await waitUntil { runs == 1 }

        sut.trigger()

        await waitUntil { runs == 2 }
    }

    func testCancelDropsThePendingAction() async throws {
        var runs = 0
        let sut = Debouncer(delay: .milliseconds(50)) { runs += 1 }

        sut.trigger()
        sut.cancel()

        // Nothing to wait for: outlast the delay.
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(runs, 0)
    }
}
