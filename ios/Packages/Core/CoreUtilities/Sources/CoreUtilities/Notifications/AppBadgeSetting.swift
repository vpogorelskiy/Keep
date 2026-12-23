import Foundation

/// Sets the number on the app icon (drafts waiting for review, ADR 0069). iOS shows it only while the
/// user allows badges (full notification permission with Badges on); otherwise the call changes nothing
/// visible.
@MainActor
public protocol AppBadgeSetting {
    /// `0` clears the badge.
    func setBadgeCount(_ count: Int) async throws
}

/// Never touches the app icon. The app uses it under UI tests, so the simulator's icon stays as it
/// was; previews and unit tests use it too.
@MainActor
public final class SilentBadgeSetter: AppBadgeSetting {
    public init() {}

    public func setBadgeCount(_ count: Int) async throws {}
}
