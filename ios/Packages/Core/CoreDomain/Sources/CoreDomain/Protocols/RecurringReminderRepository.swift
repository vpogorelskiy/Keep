#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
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
    /// Every rule's settings, after each change.
    var remindersPublisher: AnyPublisher<[RecurringReminder], Never> { get }
}
