import CoreUtilities
import UserNotifications

/// The app icon's badge through `UNUserNotificationCenter`.
@MainActor
final class UserNotificationBadgeSetter: AppBadgeSetting {
    // MARK: - Constructors

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    // MARK: - Public Methods

    func setBadgeCount(_ count: Int) async throws {
        try await center.setBadgeCount(count)
    }

    // MARK: - Private Variables

    private let center: UNUserNotificationCenter
}
