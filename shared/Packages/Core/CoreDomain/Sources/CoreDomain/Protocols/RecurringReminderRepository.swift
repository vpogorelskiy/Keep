import Foundation

/// The reminder settings per recurring rule on this device (`RecurringReminder`).
///
/// Local-only: never in the document, kept by rebuilds, removed with the rule or when another space file is
/// opened.
public protocol RecurringReminderRepository {
    /// Every rule's settings, by rule id.
    func getReminders() async throws -> [RecurringReminder]
    /// Nil when the rule has no settings yet (reminders off).
    func getReminder(ruleId: String) async throws -> RecurringReminder?
    /// Inserts or replaces the settings of `reminder.ruleId`.
    func saveReminder(_ reminder: RecurringReminder) async throws
    func deleteReminder(ruleId: String) async throws
    /// Deletes every rule's settings: "Erase all data", or another space file was opened.
    func deleteAllReminders() async throws
    /// Follows every rule's settings: the current list first, then the new one after each change.
    ///
    /// Each call starts its own stream, which ends when the task reading it is cancelled. A slow reader
    /// gets the latest list and misses the ones in between.
    func remindersUpdates() -> AsyncStream<[RecurringReminder]>
}
