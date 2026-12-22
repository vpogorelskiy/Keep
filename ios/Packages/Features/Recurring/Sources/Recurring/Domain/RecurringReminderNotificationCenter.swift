import CoreDomain
import Foundation
import RecurringApi
import UserNotifications

/// One reminder to schedule: the rule's occurrence, its text and when it fires.
public struct RecurringReminderRequest: Equatable, Sendable {
    // MARK: - Public Variables

    /// `RecurringReminderNotification.identifier(ruleId:day:)`.
    public let identifier: String
    public let body: String
    /// The rule and the day; the notification's `userInfo`.
    public let reference: RecurrenceReference
    /// Year, month, day, hour and minute without a time zone, so the reminder fires at that wall-clock
    /// time in whatever zone the device is in.
    public let dateComponents: DateComponents
    /// The same moment in the zone it was scheduled in; orders reminders, soonest first.
    public let fireDate: Date

    // MARK: - Constructors

    public init(
        reference: RecurrenceReference,
        body: String,
        dateComponents: DateComponents,
        fireDate: Date
    ) {
        identifier = RecurringReminderNotification.identifier(ruleId: reference.ruleId, day: reference.occurrenceDay)
        self.body = body
        self.reference = reference
        self.dateComponents = dateComponents
        self.fireDate = fireDate
    }
}

/// The part of `UNUserNotificationCenter` the reminder scheduler uses; a fake in tests.
@MainActor
public protocol RecurringReminderNotificationCentering {
    /// Identifiers of every pending request of the app (reminders and any other).
    func pendingRequestIdentifiers() async -> [String]
    func removePendingRequests(identifiers: [String])
    /// Adds the reminder, replacing a pending one with the same identifier.
    func add(_ request: RecurringReminderRequest) async throws
}

/// `UNUserNotificationCenter`-backed reminders: a non-repeating calendar trigger per request.
@MainActor
public final class UserNotificationReminderCenter: RecurringReminderNotificationCentering {
    // MARK: - Constructors

    public init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    // MARK: - Public Methods

    public func pendingRequestIdentifiers() async -> [String] {
        await center.pendingNotificationRequests().map(\.identifier)
    }

    public func removePendingRequests(identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    public func add(_ request: RecurringReminderRequest) async throws {
        let content = UNMutableNotificationContent()
        content.body = request.body
        content.sound = .default
        content.threadIdentifier = Constants.threadIdentifier
        content.userInfo = RecurringReminderNotification.userInfo(request.reference)
        let trigger = UNCalendarNotificationTrigger(dateMatching: request.dateComponents, repeats: false)
        try await center.add(UNNotificationRequest(identifier: request.identifier, content: content, trigger: trigger))
    }

    // MARK: - Private Variables

    private let center: UNUserNotificationCenter

    // MARK: - Constants

    private enum Constants {
        static let threadIdentifier = "recurring-reminders"
    }
}
