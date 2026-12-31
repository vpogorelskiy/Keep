import CoreUtilities
import Foundation
import RecurringApi

/// Android's `RecurringReminderNotificationCentering`: the pending reminders in a file, and one alarm for the earliest.
///
/// Android forgets alarms when the phone restarts, and keeps no list of them. So the file is what counts:
/// ``refresh()`` posts what is due and sets the alarm for the next reminder. The app calls it when the alarm fires,
/// after a restart, an update of the app and a change of the clock or time zone.
@MainActor
public final class AndroidReminderCenter: RecurringReminderNotificationCentering {
    // MARK: - Constructors

    /// - Parameter fileURL: Where the pending reminders are kept; its folder is created when needed.
    public init(
        service: any ReminderAlarmService,
        fileURL: URL,
        now: @escaping () -> Date = Date.init
    ) {
        self.service = service
        self.fileURL = fileURL
        self.now = now
    }

    // MARK: - Public Methods

    /// Posts the reminders that are due and sets the alarm for the next one.
    public func refresh() {
        postDueReminders()
        // Android may have lost the alarm, and a changed clock or zone moves it.
        alarmDate = nil
        do {
            try setNextAlarm()
        } catch {
            // The next start of the app tries again.
            Logger.shared.error("\(Constants.logTag) Can't set the next alarm: \(error)")
        }
    }

    /// Posts what is due before it answers.
    ///
    /// An alarm can be late, and the scheduler drops a reminder whose time has passed, as iOS has shown it by then.
    public func pendingRequestIdentifiers() async -> [String] {
        refresh()
        return reminders.map(\.identifier)
    }

    public func removePendingRequests(identifiers: [String]) {
        let removed = Set(identifiers)
        reminders.removeAll { removed.contains($0.identifier) }
        do {
            try save()
        } catch {
            // The list in memory is right as long as the process lives, and the next change writes it again.
            Logger.shared.error("\(Constants.logTag) Can't save the removal of \(identifiers.count) reminders: \(error)")
        }
        refresh()
    }

    public func add(_ request: RecurringReminderRequest) async throws {
        guard let reminder = PendingReminder(request) else { throw ReminderAlarmError.invalidDate }
        if !reminders.contains(reminder) {
            let previous = reminders
            reminders.removeAll { $0.identifier == reminder.identifier }
            reminders.append(reminder)
            do {
                try save()
            } catch {
                reminders = previous
                throw error
            }
        }
        try setNextAlarm()
    }

    // MARK: - Private Variables

    private let service: any ReminderAlarmService
    private let fileURL: URL
    private let now: () -> Date
    private lazy var reminders = load()
    /// What the alarm is set to, if this object knows: it isn't set again for each of many added reminders.
    private var alarmDate: Date?

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[ReminderCenter]"
    }
}

// MARK: - Private Methods

private extension AndroidReminderCenter {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = service.timeZone
        return calendar
    }

    func postDueReminders() {
        let now = now()
        let calendar = calendar
        let due = reminders
            .filter { $0.fireDate(in: calendar) <= now }
            .sorted { $0.fireDate(in: calendar) < $1.fireDate(in: calendar) }
        guard !due.isEmpty else { return }
        for reminder in due {
            post(reminder, now: now, calendar: calendar)
        }
        // After posting: a process that ends in between posts twice rather than never.
        let handled = Set(due.map(\.identifier))
        reminders.removeAll { handled.contains($0.identifier) }
        do {
            try save()
        } catch {
            Logger.shared.error("\(Constants.logTag) Can't save that \(due.count) reminders were posted: \(error)")
        }
    }

    func post(
        _ reminder: PendingReminder,
        now: Date,
        calendar: Calendar
    ) {
        guard now < reminder.expiryDate(in: calendar) else {
            Logger.shared.info("\(Constants.logTag) \(reminder.identifier) dropped: its day is over")
            return
        }
        do {
            try service.post(reminder)
            Logger.shared.info("\(Constants.logTag) \(reminder.identifier) posted \(Int(now.timeIntervalSince(reminder.fireDate(in: calendar)))) s after its time")
        } catch ReminderAlarmError.notificationsOff {
            Logger.shared.info("\(Constants.logTag) \(reminder.identifier) dropped: notifications are off")
        } catch {
            // Dropped too: what makes Android refuse a notification is still there on the next try.
            Logger.shared.error("\(Constants.logTag) \(reminder.identifier) couldn't be posted: \(error)")
        }
    }

    func setNextAlarm() throws {
        let calendar = calendar
        guard let next = reminders.map({ $0.fireDate(in: calendar) }).min() else {
            alarmDate = nil
            service.cancelAlarm()
            return
        }
        guard next != alarmDate else { return }
        alarmDate = nil
        try service.setAlarm(at: next)
        alarmDate = next
    }

    func load() -> [PendingReminder] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        do {
            return try JSONDecoder().decode([PendingReminder].self, from: Data(contentsOf: fileURL))
        } catch {
            // The scheduler makes them all again when the app is opened.
            Logger.shared.error("\(Constants.logTag) Can't read the pending reminders; starting without: \(error)")
            return []
        }
    }

    func save() throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(reminders).write(to: fileURL, options: .atomic)
    }
}
