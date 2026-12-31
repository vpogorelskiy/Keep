@testable import AppLock
import XCTest

/// A real clock: the part that matters (it keeps counting while the phone sleeps) can't be shown in a
/// test, so this checks that it is the continuous clock and that it moves with real time.
final class ContinuousUptimeClockTests: XCTestCase {
    func testAdvancesWithRealTime() {
        let clock = ContinuousUptimeClock()
        let start = clock.now

        // A real wait: the clock under test is the thing being measured.
        Thread.sleep(forTimeInterval: 0.05)

        let elapsed = clock.now - start
        XCTAssertGreaterThanOrEqual(elapsed, 0.05)
        XCTAssertLessThan(elapsed, 5)
    }

    #if canImport(Darwin)
    func testIncludesTimeAsleep() throws {
        // On a virtual machine (Xcode Cloud) the two clocks come from different sources and drift apart by
        // up to a second, so the comparison only means something on real hardware.
        try XCTSkipIf(Self.isVirtualMachine, "Continuous and uptime clocks drift apart on virtual machines")

        // The continuous clock never trails the clock that stops during sleep by more than time sync
        // explains: on Darwin `CLOCK_MONOTONIC` follows its rate corrections, so after hours of uptime
        // it can sit seconds behind the raw uptime (6 s after 13 h on a dev Mac).
        let uptime = ProcessInfo.processInfo.systemUptime
        let tolerance = Constants.readGap + uptime * Constants.maxTimeSyncSlew
        XCTAssertGreaterThanOrEqual(ContinuousUptimeClock().now + tolerance, uptime)
    }

    #else
    /// `CLOCK_BOOTTIME` counts the time asleep, `CLOCK_MONOTONIC` doesn't, so the first is never behind. A device that
    /// hasn't slept shows no difference, so this doesn't prove that sleep is counted.
    func testIsNeverBehindTheClockThatStopsAsleep() {
        var awake = timespec()
        XCTAssertEqual(clock_gettime(CLOCK_MONOTONIC, &awake), 0)

        XCTAssertGreaterThanOrEqual(ContinuousUptimeClock().now, TimeInterval(awake.tv_sec))
    }
    #endif

    #if canImport(Darwin)
    // MARK: - Private Variables

    private static var isVirtualMachine: Bool {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(Constants.virtualMachineKey, &value, &size, nil, 0) == 0 && value == 1
    }

    // MARK: - Constants

    private enum Constants {
        /// 1 when macOS runs under a hypervisor; the simulator reads its host's kernel.
        static let virtualMachineKey = "kern.hv_vmm_present"
        static let readGap: TimeInterval = 0.001
        /// The most time sync slows a clock down: 500 ppm.
        static let maxTimeSyncSlew = 0.000_5
    }
    #endif
}
