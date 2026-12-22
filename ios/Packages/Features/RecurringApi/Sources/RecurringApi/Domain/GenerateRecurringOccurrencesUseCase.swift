#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation

/// What one generator run did.
public struct RecurringOccurrencesReport: Equatable, Sendable {
    // MARK: - Public Variables

    /// Ids of the drafts created (occurrence ids).
    public var draftsCreated: [String]
    /// Ids of the transactions an automatic rule added.
    public var transactionsCreated: [String]
    /// Ids of the drafts the reconcile removed.
    public var draftsDeleted: [String]
    /// Occurrences that failed to save; retried on the next run.
    public var failedOccurrences: Int
    /// Shared rules weren't generated because no document was open; retried on the next run.
    public var skippedSharedRules: Bool
    /// The run stopped early because its task was cancelled.
    public var wasCancelled: Bool

    // MARK: - Constructors

    public init(
        draftsCreated: [String] = [],
        transactionsCreated: [String] = [],
        draftsDeleted: [String] = [],
        failedOccurrences: Int = 0,
        skippedSharedRules: Bool = false,
        wasCancelled: Bool = false
    ) {
        self.draftsCreated = draftsCreated
        self.transactionsCreated = transactionsCreated
        self.draftsDeleted = draftsDeleted
        self.failedOccurrences = failedOccurrences
        self.skippedSharedRules = skippedSharedRules
        self.wasCancelled = wasCancelled
    }
}

/// Creates the due occurrences of every rule, then reconciles drafts.
///
/// Deletes the recurring drafts that are no longer due (the occurrence was confirmed on any device, its id
/// was deleted, its day was skipped, or its rule is gone: deleted, or made private on another device),
/// removes the private copy of a rule left in both scopes by an interrupted move, and this device's reminder
/// settings of rules that are gone.
///
/// For each supported rule that hasn't ended, the due days are the latest 12 on or before today and
/// on or after `max(generateFrom, startDate)`. A day is skipped when a transaction with its occurrence
/// id exists, the id was deleted (tombstoned), the day is in `skippedDates`, or a draft has the id.
/// A draft rule saves a draft; an automatic rule saves a normal transaction, or a draft when the
/// transaction isn't valid any more (account or category deleted).
///
/// Runs are serialized with each other, so concurrent calls never create an
/// occurrence twice, and repeating a run creates nothing new. Without an open document shared rules
/// are skipped (private drafts are still made); the next run retries. A cancelled run stops between
/// occurrences. Failures are logged and tracked, and the run goes on with the next occurrence.
public protocol GenerateRecurringOccurrencesUseCase {
    @discardableResult
    func execute() async -> RecurringOccurrencesReport
}

/// Runs the generator when occurrences may have fallen due.
///
/// At launch once the store is ready, when the app comes to the foreground, when the day changes while it is
/// open, and after merges that touched rules or transactions. Triggers that arrive during a run coalesce into
/// one more run.
@MainActor
public protocol RecurringOccurrencesRunning: AnyObject {
    /// Emits each run's report: the hook for rescheduling reminders after the occurrences changed.
    var runCompletedPublisher: AnyPublisher<RecurringOccurrencesReport, Never> { get }

    /// Starts listening for the triggers and schedules the first run. Later calls do nothing.
    func start()

    /// Runs the generator now (after any run in progress) and returns its report.
    ///
    /// A tapped reminder needs its draft to exist, a saved rule may have due days.
    @discardableResult
    func runNow() async -> RecurringOccurrencesReport
}
