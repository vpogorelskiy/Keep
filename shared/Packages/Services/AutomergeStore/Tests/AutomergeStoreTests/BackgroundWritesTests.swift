@testable import AutomergeStore
import TestSupport
import XCTest

final class BackgroundWritesTests: XCTestCase {
    func testRequests_DuringAWrite_LeadToOneMore() async {
        let sut = BackgroundWrites()
        let gate = AsyncGate()
        let log = WriteLog()
        let write: () async -> Void = {
            await log.started()
            await gate.wait()
        }
        sut.request(write)
        await log.waitForFirst()

        sut.request(write)
        sut.request(write)
        sut.request(write)
        await gate.open()
        await sut.finish()

        let count = await log.count
        XCTAssertEqual(count, 2)
    }

    func testRequest_AfterTheOthersFinished_WritesAgain() async {
        let sut = BackgroundWrites()
        let log = WriteLog()
        sut.request { await log.started() }
        await sut.finish()

        sut.request { await log.started() }
        await sut.finish()

        let count = await log.count
        XCTAssertEqual(count, 2)
    }

    func testCancel_DropsTheRequestsThatHaventStarted() async {
        let sut = BackgroundWrites()
        let gate = AsyncGate()
        let log = WriteLog()
        let write: () async -> Void = {
            await log.started()
            await gate.wait()
        }
        sut.request(write)
        await log.waitForFirst()
        sut.request(write)

        sut.cancel()
        sut.request(write)
        await gate.open()
        await sut.finish()

        let count = await log.count
        XCTAssertEqual(count, 1)
    }

    func testFinish_WithoutARequest_Returns() async {
        await BackgroundWrites().finish()
    }
}

// MARK: - WriteLog

private actor WriteLog {
    // MARK: - Public Variables

    private(set) var count = 0

    // MARK: - Public Methods

    func started() async {
        count += 1
        await first.open()
    }

    func waitForFirst() async {
        await first.wait()
    }

    // MARK: - Private Variables

    private let first = AsyncGate()
}
