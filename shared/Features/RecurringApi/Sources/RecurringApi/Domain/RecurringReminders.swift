import CoreDomain
import Foundation

/// Whether recurring reminders can reach the user, as the Repeat sheet and the rule form show it.
public enum RecurringReminderPermission: Equatable, Sendable {
    /// Notifications are on (banners, or quietly in Notification Center).
    case allowed
    /// Not asked yet: turning Remind me on asks.
    case notDetermined
    /// Turned off for the app in Settings › Notifications: Remind me stays on, the form says so.
    ///
    /// On Android also when only the reminders' channel is off there.
    case denied
}

/// Local notifications on the due day of rules with a reminder, on this device.
///
/// For each rule whose reminder is on (`RecurringReminderRepository`) it keeps up to 7 pending
/// notifications: the rule's next occurrences on or after today that are still to be handled (not
/// skipped, not past the end date), at the reminder's time of day in the device's time zone, so the
/// rule keeps reminding while the app stays closed. At most 60 are pending overall, soonest first
/// (iOS keeps 64). They are rescheduled after every generator run, when rules or reminder settings change (also
/// from sync, another file or Erase all data), when the app comes to the foreground and when the clock
/// or time zone changes. Only notifications this scheduler made are ever removed.
@MainActor
public protocol RecurringRemindersScheduling: AnyObject {
    /// Starts listening for the triggers above and schedules once. Later calls do nothing.
    func start()

    /// Replaces the pending reminders now (after a reschedule in progress).
    func rescheduleNow() async

    /// The current permission; `.denied` shows the "Notifications are off" footnote.
    func permission() async -> RecurringReminderPermission

    /// The permission each time a reschedule read it again, from the call on: back from the system's settings, and
    /// after ``requestPermission()``.
    func permissionUpdates() -> AsyncStream<RecurringReminderPermission>

    /// Asks for notifications (the system prompt) unless the user already answered, then
    /// reschedules. Call it when Remind me is turned on.
    /// - Returns: the permission afterwards.
    @discardableResult
    func requestPermission() async -> RecurringReminderPermission
}

/// A recurring reminder's notification: its identifier and `userInfo` (the rule and the occurrence
/// day), which the notification tap reads back to open the occurrence.
public enum RecurringReminderNotification {
    // MARK: - Public Variables

    public static let ruleIdKey = "recurringRuleId"
    public static let occurrenceDayKey = "recurringOccurrenceDay"
    /// Every reminder's identifier starts with it, so only reminders are ever removed (never Siri
    /// draft notifications).
    public static let identifierPrefix = "recurring-reminder."

    // MARK: - Public Methods

    /// `recurring-reminder.<rule id>.<yyyy-MM-dd>`.
    public static func identifier(
        ruleId: String,
        day: CalendarDay
    ) -> String {
        "\(identifierPrefix)\(ruleId).\(day.stringValue)"
    }

    /// Returns whether a notification request identifier belongs to a recurring reminder.
    public static func isReminder(identifier: String) -> Bool {
        identifier.hasPrefix(identifierPrefix)
    }

    /// Returns the `userInfo` for a reminder of the occurrence.
    public static func userInfo(_ reference: RecurrenceReference) -> [AnyHashable: Any] {
        [ruleIdKey: reference.ruleId, occurrenceDayKey: reference.occurrenceDay.stringValue]
    }

    /// The occurrence a tapped reminder stands for, or `nil` for any other notification.
    public static func reference(from userInfo: [AnyHashable: Any]) -> RecurrenceReference? {
        guard let ruleId = userInfo[ruleIdKey] as? String,
              let dayString = userInfo[occurrenceDayKey] as? String,
              let day = CalendarDay(string: dayString)
        else { return nil }
        return RecurrenceReference(ruleId: ruleId, occurrenceDay: day)
    }
}

/// The reminder settings of one rule on this device, for the Recurring form.
public protocol GetRecurringReminderUseCase {
    /// Nil when the rule has none yet (reminders off, 9:00).
    func execute(ruleId: String) async throws -> RecurringReminder?
}

/// Saves this device's reminder settings of one rule (Remind me, Reminder time). The scheduler picks
/// the change up and reschedules.
public protocol SaveRecurringReminderUseCase {
    func execute(reminder: RecurringReminder) async throws
}
