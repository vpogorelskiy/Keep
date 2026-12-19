import Assets
import CoreUtilities
import Foundation
import UserNotifications

/// Tells the user what became of a Siri entry.
@MainActor
public protocol DraftNotifying {
    func postDraftSaved(
        _ summary: VoiceDraftSummary,
        spokenText: String,
        draftId: String
    ) async
    func postNotSaved(
        _ failure: VoiceEntryFailure,
        spokenText: String
    ) async
}

/// `UNUserNotificationCenter`-backed draft notifications, and the app's notification permission
/// (`NotificationAuthorizing`), which recurring reminders share.
@MainActor
public final class UserNotificationDraftNotifier: NotificationAuthorizing, DraftNotifying {
    // MARK: - Public Variables

    /// What both requests ask for. `.badge` lets the app icon show the number of drafts (ADR 0069); iOS
    /// shows no badges under provisional authorization, so they appear once the user allows full
    /// notifications. Asking for it adds no prompt.
    static let quietAuthorizationOptions: UNAuthorizationOptions = [.alert, .sound, .badge, .provisional]
    static let fullAuthorizationOptions: UNAuthorizationOptions = [.alert, .sound, .badge]

    // MARK: - Constructors

    public init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    // MARK: - Public Methods

    public func permission() async -> NotificationPermission {
        let status = await center.notificationSettings().authorizationStatus
        switch status {
        case .authorized, .ephemeral:
            return .allowed
        case .provisional:
            return .quiet
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        @unknown default:
            // A status from a newer iOS: treated as off, so nothing is scheduled that may not show.
            Logger.shared.error("[DraftNotifier] Unknown notification authorization status \(status.rawValue); treated as denied")
            return .denied
        }
    }

    public func requestQuietPermissionIfNeeded() async {
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        await requestAuthorization(options: Self.quietAuthorizationOptions)
    }

    public func requestFullPermissionIfNeeded() async {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined, .provisional:
            await requestAuthorization(options: Self.fullAuthorizationOptions)
        default:
            return
        }
    }

    public func postDraftSaved(
        _ summary: VoiceDraftSummary,
        spokenText: String,
        draftId: String
    ) async {
        let content = UNMutableNotificationContent()
        content.title = Strings.VoiceInput.siriNotificationSavedTitle
        content.subtitle = Strings.VoiceInput.quoted(spokenText)
        content.body = summary.text
        content.threadIdentifier = Constants.threadIdentifier
        content.userInfo = DraftNotification.userInfo(draftId: draftId)
        await add(content, id: draftId)
    }

    public func postNotSaved(
        _ failure: VoiceEntryFailure,
        spokenText: String
    ) async {
        let content = UNMutableNotificationContent()
        content.title = Strings.VoiceInput.siriNotificationNotSavedTitle
        content.subtitle = Strings.VoiceInput.quoted(spokenText)
        content.body = failure.message
        content.threadIdentifier = Constants.threadIdentifier
        await add(content, id: UUID().uuidString)
    }

    // MARK: - Private Variables

    private let center: UNUserNotificationCenter

    // MARK: - Constants

    private enum Constants {
        static let threadIdentifier = "siri-drafts"
    }
}

// MARK: - Private Methods

private extension UserNotificationDraftNotifier {
    func requestAuthorization(options: UNAuthorizationOptions) async {
        do {
            _ = try await center.requestAuthorization(options: options)
        } catch {
            Logger.shared.error("[DraftNotifier] Authorization request failed: \(error)")
        }
    }

    /// Skipped while notifications are off.
    ///
    /// The draft is saved either way, and Siri's "accepted" answer then says the draft will appear in the app
    /// instead of promising a notification.
    func add(
        _ content: UNMutableNotificationContent,
        id: String
    ) async {
        guard await permission().canDeliver else {
            Logger.shared.info("[DraftNotifier] Notifications are off; not posting")
            return
        }
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
        } catch {
            Logger.shared.error("[DraftNotifier] Posting failed: \(error)")
        }
    }
}

/// Never prompts and never posts. The app uses it under UI tests, so no permission alert covers the
/// screen; previews and unit tests use it too.
@MainActor
public final class SilentDraftNotifier: NotificationAuthorizing, DraftNotifying {
    public init() {}

    public func permission() async -> NotificationPermission { .notDetermined }
    public func requestQuietPermissionIfNeeded() async {}
    public func requestFullPermissionIfNeeded() async {}
    public func postDraftSaved(
        _ summary: VoiceDraftSummary,
        spokenText: String,
        draftId: String
    ) async {}
    public func postNotSaved(
        _ failure: VoiceEntryFailure,
        spokenText: String
    ) async {}
}
