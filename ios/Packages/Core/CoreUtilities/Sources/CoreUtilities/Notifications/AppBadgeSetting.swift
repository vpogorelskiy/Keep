import Foundation
import UserNotifications

/// Sets the number on the app icon (drafts waiting for review, ADR 0069). iOS shows it only while the
/// user allows badges (full notification permission with Badges on); otherwise the call changes nothing
/// visible.
@MainActor
public protocol AppBadgeSetting {
    /// `0` clears the badge.
    func setBadgeCount(_ count: Int) async throws
}

/// `UNUserNotificationCenter`-backed badge.
@MainActor
public final class UserNotificationBadgeSetter: AppBadgeSetting {
    // MARK: - Constructors

    public init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    // MARK: - Public Methods

    public func setBadgeCount(_ count: Int) async throws {
        try await center.setBadgeCount(count)
    }

    // MARK: - Private Variables

    private let center: UNUserNotificationCenter
}

/// Never touches the app icon. The app uses it under UI tests, so the simulator's icon stays as it
/// was; previews and unit tests use it too.
@MainActor
public final class SilentBadgeSetter: AppBadgeSetting {
    public init() {}

    public func setBadgeCount(_ count: Int) async throws {}
}
