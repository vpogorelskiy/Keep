import CoreDomain
import Foundation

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

/// The part of the platform's notification center the reminder scheduler uses; a fake in tests.
@MainActor
public protocol RecurringReminderNotificationCentering {
    /// Identifiers of every pending request of the app (reminders and any other).
    func pendingRequestIdentifiers() async -> [String]
    func removePendingRequests(identifiers: [String])
    /// Adds the reminder, replacing a pending one with the same identifier.
    func add(_ request: RecurringReminderRequest) async throws
}
