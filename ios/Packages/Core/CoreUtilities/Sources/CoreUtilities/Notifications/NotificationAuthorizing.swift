import Foundation

/// Whether the app's local notifications (Siri drafts, recurring reminders) can reach the user.
public enum NotificationPermission: Equatable, Sendable {
    /// Banners and sound.
    case allowed
    /// Delivered quietly to Notification Center (provisional authorization).
    case quiet
    /// Not asked yet.
    case notDetermined
    /// Turned off for the app in Settings › Notifications.
    case denied

    /// Whether a notification posted now reaches the user at all (loudly or quietly).
    public var canDeliver: Bool {
        switch self {
        case .allowed, .quiet: true
        case .notDetermined, .denied: false
        }
    }
}

/// The app's notification permission, shared by Siri drafts and recurring reminders. Never asked
/// during a Siri run: the app asks for quiet delivery at launch, and for banners on the first in-app
/// voice capture (ADR 0036) or when a recurring rule's reminder is first turned on.
@MainActor
public protocol NotificationAuthorizing {
    func permission() async -> NotificationPermission
    /// Provisional authorization: no prompt, notifications go quietly to Notification Center.
    func requestQuietPermissionIfNeeded() async
    /// The system prompt, unless the user has already answered it.
    func requestFullPermissionIfNeeded() async
}
