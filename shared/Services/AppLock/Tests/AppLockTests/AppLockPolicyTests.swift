@testable import AppLock
import AppLockApi
import XCTest

final class AppLockPolicyTests: XCTestCase {
    func testDoesNotLockWithoutABackgroundTrip() {
        let policy = AppLockPolicy()

        XCTAssertFalse(policy.shouldLock(at: 5_000, delay: .immediately))
    }

    func testImmediatelyLocksAfterAnyTimeInTheBackground() {
        var policy = AppLockPolicy()
        policy.didEnterBackground(at: 100)

        XCTAssertTrue(policy.shouldLock(at: 100, delay: .immediately))
    }

    func testOneMinuteLocksOnlyAfterAMinute() {
        var policy = AppLockPolicy()
        policy.didEnterBackground(at: 100)

        XCTAssertFalse(policy.shouldLock(at: 159.9, delay: .oneMinute))
        XCTAssertTrue(policy.shouldLock(at: 160, delay: .oneMinute))
    }

    func testFiveMinutesLocksOnlyAfterFiveMinutes() {
        var policy = AppLockPolicy()
        policy.didEnterBackground(at: 100)

        XCTAssertFalse(policy.shouldLock(at: 399, delay: .fiveMinutes))
        XCTAssertTrue(policy.shouldLock(at: 400, delay: .fiveMinutes))
    }

    func testRepeatedBackgroundEventsKeepTheFirstTime() {
        var policy = AppLockPolicy()
        policy.didEnterBackground(at: 100)
        policy.didEnterBackground(at: 150)

        XCTAssertTrue(policy.shouldLock(at: 160, delay: .oneMinute))
    }

    func testResetStartsANewCount() {
        var policy = AppLockPolicy()
        policy.didEnterBackground(at: 100)
        policy.reset()

        XCTAssertNil(policy.backgroundedAt)
        XCTAssertFalse(policy.shouldLock(at: 1_000, delay: .immediately))
    }

    func testAnUnreadableClockLocks() {
        var unreadableStart = AppLockPolicy()
        unreadableStart.didEnterBackground(at: .nan)
        var unreadableEnd = AppLockPolicy()
        unreadableEnd.didEnterBackground(at: 100)

        XCTAssertTrue(unreadableStart.shouldLock(at: 101, delay: .fiveMinutes))
        XCTAssertTrue(unreadableEnd.shouldLock(at: .nan, delay: .fiveMinutes))
    }

    func testAClockThatRunsBackwardsLocks() {
        var policy = AppLockPolicy()
        policy.didEnterBackground(at: 100)

        XCTAssertTrue(policy.shouldLock(at: 99, delay: .fiveMinutes))
    }

    func testDelayIntervals() {
        XCTAssertEqual(AppLockDelay.immediately.interval, 0)
        XCTAssertEqual(AppLockDelay.oneMinute.interval, 60)
        XCTAssertEqual(AppLockDelay.fiveMinutes.interval, 300)
    }
}
