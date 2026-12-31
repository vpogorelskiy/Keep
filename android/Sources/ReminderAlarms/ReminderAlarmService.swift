import Foundation

/// The parts of Android that reminders need: the alarm clock, the notification and the time zone.
///
/// The app implements it over `AlarmManager` and `NotificationManager`.
@MainActor
public protocol ReminderAlarmService: AnyObject {
    /// The device's zone now. Foundation can keep the one the process started with.
    var timeZone: TimeZone { get }

    /// Wakes the app at `date` or a little later, in place of the alarm set before.
    ///
    /// The app then calls ``AndroidReminderCenter/refresh()``.
    func setAlarm(at date: Date) throws

    func cancelAlarm()

    /// Shows the reminder's notification, in place of one with the same identifier.
    ///
    /// - Throws: ``ReminderAlarmError/notificationsOff`` when the user turned them off.
    func post(_ reminder: PendingReminder) throws
}

public enum ReminderAlarmError: Error, Equatable, Sendable {
    /// The request names no complete, existing date.
    case invalidDate
    case notificationsOff
    /// Android refused the alarm or the notification; the log has the reason.
    case refused
}
