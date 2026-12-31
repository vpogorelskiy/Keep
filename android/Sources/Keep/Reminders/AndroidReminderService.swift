import Assets
import CoreUtilities
import Foundation
import Recurring
import ReminderAlarms

/// Android's alarms, notifications and their permission for the reminder center.
@MainActor
final class AndroidReminderService {
    // MARK: - Public Methods

    /// Creates the notification channel, so the system's settings have it before the first reminder.
    ///
    /// A channel that exists gets its name in the language the app started with: a new language needs a restart, as all
    /// texts of the app do.
    func updateChannel() {
        bridge.updateChannel(Strings.Recurring.reminderChannel)
    }

    // MARK: - Private Variables

    private let bridge = ReminderBridge()

    // MARK: - Constants

    private enum Constants {
        static let millisecondsPerSecond = 1_000.0
        static let logTag = "[AndroidReminderService]"
        /// The prompt went away without an answer.
        static let noAnswer = -1
    }
}

// MARK: - ReminderAlarmService

extension AndroidReminderService: ReminderAlarmService {
    var timeZone: TimeZone {
        let identifier = bridge.timeZone()
        guard let timeZone = TimeZone(identifier: identifier) else {
            Logger.shared.error("\(Constants.logTag) Foundation doesn't know the time zone \(identifier)")
            return .current
        }
        return timeZone
    }

    func setAlarm(at date: Date) throws {
        if let failure = bridge.setAlarm(Int64(date.timeIntervalSince1970 * Constants.millisecondsPerSecond)) {
            Logger.shared.error("\(Constants.logTag) The alarm wasn't set: \(failure)")
            throw ReminderAlarmError.refused
        }
    }

    func cancelAlarm() {
        bridge.cancelAlarm()
    }

    func post(_ reminder: PendingReminder) throws {
        updateChannel()
        guard bridge.isGranted(), !bridge.isTurnedOff() else { throw ReminderAlarmError.notificationsOff }
        let failure = bridge.post(
            reminder.identifier,
            text: reminder.body,
            ruleId: reminder.ruleId,
            day: reminder.occurrenceDay.stringValue
        )
        if let failure {
            Logger.shared.error("\(Constants.logTag) The notification wasn't shown: \(failure)")
            throw ReminderAlarmError.refused
        }
    }
}

// MARK: - NotificationPermissionService

extension AndroidReminderService: NotificationPermissionService {
    var isGranted: Bool { bridge.isGranted() }
    var isTurnedOff: Bool { bridge.isTurnedOff() }
    var wasAsked: Bool { bridge.wasAsked() }

    func request() async {
        let answer: Int = await withCheckedContinuation { continuation in
            let failure = bridge.request { continuation.resume(returning: $0) }
            if let failure {
                Logger.shared.error("\(Constants.logTag) Can't ask for notifications: \(failure)")
                continuation.resume(returning: Constants.noAnswer)
            }
        }
        Logger.shared.info("\(Constants.logTag) The notification prompt ended with \(answer)")
    }
}
