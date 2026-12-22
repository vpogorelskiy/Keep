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

    func add(_ request: RecurringReminderRequest) async throws {
        let trigger = UNCalendarNotificationTrigger(dateMatching: request.dateComponents, repeats: false)
        try await center.add(UNNotificationRequest(
            identifier: request.identifier,
            content: Self.content(for: request),
            trigger: trigger
        ))
    }

    // MARK: - Private Variables

    private let center: UNUserNotificationCenter

    // MARK: - Constants

    private enum Constants {
        static let threadIdentifier = "recurring-reminders"
    }
}
