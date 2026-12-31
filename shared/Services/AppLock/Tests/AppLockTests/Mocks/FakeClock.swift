import AppLock
import Foundation

final class FakeClock: AppLockClock {
    var now: TimeInterval = 1_000
}
