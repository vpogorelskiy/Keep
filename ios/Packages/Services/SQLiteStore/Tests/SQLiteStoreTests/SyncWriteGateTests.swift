import StorageApi
@testable import SQLiteStore
import XCTest

final class SyncWriteGateTests: XCTestCase {
    func testOperations_RunOneAtATime() async throws {
        let gate = SyncWriteGate()
        let log = EventLog()

        async let first: Void = gate.write {
            await log.append("first-start")
            // Keeps the gate busy while the test queues more work; the gate's queue isn't observable.
            try await Task.sleep(nanoseconds: 50_000_000)
            await log.append("first-end")
        }
        // Lets the work started above reach the gate first; there is no state to wait for.
        try await Task.sleep(nanoseconds: 10_000_000)
        async let second: Void = gate.exclusively {
            await log.append("second")
        }
        _ = try await (first, second)

        let events = await log.events
        XCTAssertEqual(events, ["first-start", "first-end", "second"])
    }

    func testFailedWrite_RequestsResyncAndRethrows() async {
        let gate = SyncWriteGate()
        let resync = expectation(description: "resync requested")
        await gate.setResyncHandler { resync.fulfill() }

        do {
            try await gate.write { throw TestError() }
            XCTFail("expected error")
        } catch {
            XCTAssertTrue(error is TestError)
        }
        await fulfillment(of: [resync], timeout: 1)
    }

    func testCancelledWrite_DoesNotRequestResync() async {
        let gate = SyncWriteGate()
        let resync = expectation(description: "resync requested")
        resync.isInverted = true
        await gate.setResyncHandler { resync.fulfill() }

        do {
            try await gate.write { throw CancellationError() }
            XCTFail("expected error")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
        await fulfillment(of: [resync], timeout: 0.1)
    }

    func testSuccessfulWrite_DoesNotRequestResync() async throws {
        let gate = SyncWriteGate()
        let resync = expectation(description: "resync requested")
        resync.isInverted = true
        await gate.setResyncHandler { resync.fulfill() }

        let value = try await gate.write { 42 }

        XCTAssertEqual(value, 42)
        await fulfillment(of: [resync], timeout: 0.1)
    }

    func testHolding_WriteWaitsUntilOpened() async throws {
        let gate = SyncWriteGate(access: .holding)
        let log = EventLog()

        async let write: Void = gate.write { await log.append("write") }
        // Asserting that the write did not run: give it time to.
        // Keeps the gate busy while the test queues more work; the gate's queue isn't observable.
        try await Task.sleep(nanoseconds: 50_000_000)
        let eventsWhileHolding = await log.events
        XCTAssertEqual(eventsWhileHolding, [])

        await gate.open()
        try await write

        let events = await log.events
        XCTAssertEqual(events, ["write"])
    }

    func testHolding_RehydrationStillRuns() async {
        let gate = SyncWriteGate(access: .holding)

        let value = await gate.exclusively { 7 }

        XCTAssertEqual(value, 7)
    }

    func testHolding_ThenRefused_WriteFailsWithoutRunning() async throws {
        let gate = SyncWriteGate(access: .holding)
        let log = EventLog()
        let write = Task { try await gate.write { await log.append("write") } }
        // Lets the work started above reach the gate first; there is no state to wait for.
        try await Task.sleep(nanoseconds: 20_000_000)

        await gate.refuse(because: .unavailable(.missing))

        await assertRefused(write, availability: .unavailable(.missing))
        let events = await log.events
        XCTAssertEqual(events, [])
    }

    func testRefusing_WriteFailsWithoutRunningOrRequestingResync() async {
        let gate = SyncWriteGate(access: .refusing(.unavailable(.timedOut)))
        let resync = expectation(description: "resync requested")
        resync.isInverted = true
        await gate.setResyncHandler { resync.fulfill() }
        let log = EventLog()

        let write = Task { try await gate.write { await log.append("write") } }

        await assertRefused(write, availability: .unavailable(.timedOut))
        let events = await log.events
        XCTAssertEqual(events, [])
        await fulfillment(of: [resync], timeout: 0.1)
    }

    func testRefusing_StaysRefusingWhenARetryHolds() async throws {
        let gate = SyncWriteGate(access: .refusing(.unavailable(.timedOut)))

        await gate.hold()

        let access = await gate.access
        XCTAssertEqual(access, .refusing(.unavailable(.timedOut)))
    }

    func testRefuse_WaitsForTheWriteInProgress() async throws {
        let gate = SyncWriteGate()
        let log = EventLog()

        async let write: Void = gate.write {
            // Keeps the gate busy while the test queues more work; the gate's queue isn't observable.
            try await Task.sleep(nanoseconds: 50_000_000)
            await log.append("write-end")
        }
        // Lets the work started above reach the gate first; there is no state to wait for.
        try await Task.sleep(nanoseconds: 10_000_000)
        await gate.refuse(because: .unavailable(.missing))
        await log.append("refused")
        try await write

        let events = await log.events
        XCTAssertEqual(events, ["write-end", "refused"])
    }

    func testRecheckThatLosesTheFile_WaitsForTheWriteInProgressAndRefusesTheNextOne() async throws {
        let gate = SyncWriteGate()
        let sharing = MockCloudSharing()
        sharing.availabilitySubject.send(.available)
        sharing.onRecheck = { sharing.availabilitySubject.send(.unavailable(.missing)) }
        let log = EventLog()

        let first = Task {
            try await gate.write {
                // Keeps the gate busy while the test queues more work; the gate's queue isn't observable.
                try await Task.sleep(nanoseconds: 50_000_000)
                await log.append("first-end")
            }
        }
        // Lets the work started above reach the gate first; there is no state to wait for.
        try await Task.sleep(nanoseconds: 10_000_000)
        let recheck = Task { await gate.recheckOpenSharedFile(sharing) }
        // Lets the work started above reach the gate first; there is no state to wait for.
        try await Task.sleep(nanoseconds: 10_000_000)
        let second = Task { try await gate.write { await log.append("second") } }

        try await first.value
        await recheck.value
        await assertRefused(second, availability: .unavailable(.missing))
        let events = await log.events
        XCTAssertEqual(events, ["first-end"])
        XCTAssertEqual(sharing.recheckCount, 1)
    }

    func testRecheckOfAHealthyFile_KeepsWritesOpen() async throws {
        let gate = SyncWriteGate()
        let sharing = MockCloudSharing()
        sharing.availabilitySubject.send(.available)

        await gate.recheckOpenSharedFile(sharing)

        let access = await gate.access
        XCTAssertEqual(access, .open)
    }

}

// MARK: - Private Methods

private extension SyncWriteGateTests {
    func assertRefused(
        _ write: Task<Void, Error>,
        availability: DocumentAvailability,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            try await write.value
            XCTFail("expected the write to be refused", file: file, line: line)
        } catch let error as DocumentUnavailableError {
            XCTAssertEqual(error.availability, availability, file: file, line: line)
        } catch {
            XCTFail("unexpected error \(error)", file: file, line: line)
        }
    }
}

private struct TestError: Error {}

private actor EventLog {
    private(set) var events: [String] = []

    func append(_ event: String) {
        events.append(event)
    }
}
