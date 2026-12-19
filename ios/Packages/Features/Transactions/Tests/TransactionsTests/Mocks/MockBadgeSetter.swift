import CoreUtilities
import Foundation

/// Records the badge counts set, in order; `failuresLeft` makes the next calls throw.
@MainActor
final class MockBadgeSetter: AppBadgeSetting {
    // MARK: - Public Variables

    private(set) var counts: [Int] = []
    private(set) var failedCounts: [Int] = []
    var failuresLeft = 0

    // MARK: - Public Methods

    func setBadgeCount(_ count: Int) async throws {
        if failuresLeft > 0 {
            failuresLeft -= 1
            failedCounts.append(count)
            throw MockBadgeError.failed
        }
        counts.append(count)
    }
}

enum MockBadgeError: Error {
    case failed
}
