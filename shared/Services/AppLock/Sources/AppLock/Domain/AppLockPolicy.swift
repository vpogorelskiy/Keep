import AppLockApi
import CoreUtilities
import Foundation

/// A monotonic clock for measuring time in the background. Changing the device's date and time
/// doesn't move it, so it can't be used to skip the lock.
public protocol AppLockClock {
    /// Seconds since an arbitrary fixed point, never going backwards while the app runs.
    var now: TimeInterval { get }
}

/// Time since boot that keeps counting while the device sleeps, the clock behind Swift's `ContinuousClock`:
/// `CLOCK_MONOTONIC` on Apple's systems, `CLOCK_BOOTTIME` on Android, whose `CLOCK_MONOTONIC` stops. Not
/// `ProcessInfo.systemUptime`: it stops while the phone sleeps, so a phone left locked for an hour could come back
/// with a minute counted and skip the Require delay.
struct ContinuousUptimeClock: AppLockClock {
    // MARK: - Public Variables

    /// Not a number when the clock can't be read; ``AppLockPolicy`` locks then.
    var now: TimeInterval {
        #if canImport(Darwin)
        return TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC)) / Constants.nanosecondsPerSecond
        #else
        var time = timespec()
        guard clock_gettime(CLOCK_BOOTTIME, &time) == 0 else {
            Logger.shared.error("[AppLock] The clock can't be read")
            return .nan
        }
        return TimeInterval(time.tv_sec) + TimeInterval(time.tv_nsec) / Constants.nanosecondsPerSecond
        #endif
    }

    // MARK: - Constants

    private enum Constants {
        static let nanosecondsPerSecond: TimeInterval = 1_000_000_000
    }
}

/// When the app has to lock again after a trip to the background. A cold launch always locks; that
/// is decided by `AppLockController.start()`, not here.
struct AppLockPolicy {
    // MARK: - Public Variables

    /// When the current trip to the background began, on `AppLockClock`: the first move to the
    /// background since the app was last active. `nil` while in the foreground.
    private(set) var backgroundedAt: TimeInterval?

    // MARK: - Public Methods

    /// Records the first move to the background; later ones (without a return in between) keep it.
    mutating func didEnterBackground(at time: TimeInterval) {
        if backgroundedAt == nil {
            backgroundedAt = time
        }
    }

    /// Whether returning to the foreground at `time` needs an unlock.
    ///
    /// Only a trip that is known to be shorter than the delay needs none: a time that isn't a number or runs
    /// backwards locks.
    func shouldLock(at time: TimeInterval, delay: AppLockDelay) -> Bool {
        guard let backgroundedAt else { return false }
        let elapsed = time - backgroundedAt
        return !(elapsed >= 0 && elapsed < delay.interval)
    }

    /// Back in the foreground: the next trip to the background starts a new count.
    mutating func reset() {
        backgroundedAt = nil
    }
}
