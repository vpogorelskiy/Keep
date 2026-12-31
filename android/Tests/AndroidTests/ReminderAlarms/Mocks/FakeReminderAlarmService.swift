import Foundation
import ReminderAlarms

@MainActor
final class FakeReminderAlarmService: ReminderAlarmService {
    var timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
    var alarmError: Error?
    var postError: Error?
    private(set) var alarm: Date?
    private(set) var alarmCount = 0
    private(set) var posted: [PendingReminder] = []

    func setAlarm(at date: Date) throws {
        if let alarmError { throw alarmError }
        alarm = date
        alarmCount += 1
    }

    func cancelAlarm() {
        alarm = nil
    }

    func post(_ reminder: PendingReminder) throws {
        if let postError { throw postError }
        posted.append(reminder)
    }

    /// Android forgets the alarms of a phone that restarts and of an app that is force-stopped.
    func forgetAlarm() {
        alarm = nil
    }
}

@MainActor
final class FakeNotificationPermissionService: NotificationPermissionService {
    var isGranted = false
    var isTurnedOff = false
    var wasAsked = false
    /// The answer to the prompt; `nil` when it can't be shown.
    var answer: Bool?
    private(set) var requestCount = 0

    func request() async {
        requestCount += 1
        guard let answer else { return }
        wasAsked = true
        isGranted = answer
    }
}
