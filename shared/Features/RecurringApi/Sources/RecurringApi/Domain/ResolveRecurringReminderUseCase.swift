import CoreDomain
import Foundation

/// What a tapped recurring reminder opens.
public enum RecurringReminderTarget: Equatable, Sendable {
    /// The occurrence waits to be confirmed.
    case draft(id: String)
    /// A saved transaction: an automatic rule's occurrence, or one confirmed (on any device).
    case transaction(id: String)
    /// The occurrence was skipped or deleted, or can't be read: "Couldn't open this transaction".
    case unavailable
}

/// Finds what a tapped reminder opens.
@MainActor
public protocol ResolveRecurringReminderUseCase {
    /// Returns the occurrence's draft or transaction, after a generator run that makes sure it exists.
    ///
    /// - Returns: `nil` when nothing opens and nothing is said: the calling task was cancelled (a newer tap), or the
    ///   space can't be opened, before the run or once it waited for the space.
    func execute(reference: RecurrenceReference) async -> RecurringReminderTarget?
}
