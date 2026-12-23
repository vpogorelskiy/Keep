import Foundation
import RecurringApi
import UserNotifications

/// Recurring reminders through `UNUserNotificationCenter`: a non-repeating calendar trigger per request.
@MainActor
final class UserNotificationReminderCenter: RecurringReminderNotificationCentering {
    // MARK: - Constructors

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    // MARK: - Public Methods

    static func content(for request: RecurringReminderRequest) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.body = request.body
        content.sound = .default
        content.threadIdentifier = Constants.threadIdentifier
        content.userInfo = RecurringReminderNotification.userInfo(request.reference)
        return content
    }

    func pendingRequestIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    func removePendingRequests(identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    static func notificationRequest(for request: RecurringReminderRequest) -> UNNotificationRequest {
        UNNotificationRequest(
            identifier: request.identifier,
            content: content(for: request),
            trigger: UNCalendarNotificationTrigger(dateMatching: request.dateComponents, repeats: false)
        )
    }

    func add(_ request: RecurringReminderRequest) async throws {
        try await center.add(Self.notificationRequest(for: request))
    }

    // MARK: - Private Variables

    private let center: UNUserNotificationCenter

    // MARK: - Constants

    private enum Constants {
        static let threadIdentifier = "recurring-reminders"
    }
}
