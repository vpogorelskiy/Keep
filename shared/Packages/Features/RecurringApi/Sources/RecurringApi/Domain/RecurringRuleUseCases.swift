import CoreDomain
import Foundation

// Recurring rules: listing, editing, deleting and moving them between this device and the
// shared space file. Their occurrences are made by `GenerateRecurringOccurrencesUseCase`.

/// A rule as listed in Settings › Manage › Recurring.
public struct RecurringRuleListItem: Identifiable, Equatable, Sendable {
    // MARK: - Public Variables

    /// Where a recurring rule stands.
    public enum Status: Equatable, Sendable {
        /// Generating; `nextOccurrence` is set unless the schedule has no day left.
        case active
        /// Its end date is before today: no more occurrences.
        case ended
        /// Written by a newer app (unknown type or frequency): not generated, can't be edited.
        case unsupported
    }

    public let rule: RecurringRule
    public let status: Status
    /// The next day an occurrence falls due (today included), skipping skipped days.
    ///
    /// Nil when there is none (ended, unsupported, or no day left before the end date).
    public let nextOccurrence: CalendarDay?

    public var id: String { rule.id }

    // MARK: - Constructors

    public init(
        rule: RecurringRule,
        status: Status,
        nextOccurrence: CalendarDay?
    ) {
        self.rule = rule
        self.status = status
        self.nextOccurrence = nextOccurrence
    }
}

/// The rules list: active rules by next date (rules without one last), then ended rules, the most
/// recently ended first.
public struct RecurringRuleList: Equatable, Sendable {
    // MARK: - Public Variables

    public static let empty = RecurringRuleList(active: [], ended: [])

    /// Active rules, then unsupported ones (listed without a next date).
    public let active: [RecurringRuleListItem]
    public let ended: [RecurringRuleListItem]

    public var count: Int { active.count + ended.count }
    public var isEmpty: Bool { active.isEmpty && ended.isEmpty }

    // MARK: - Constructors

    public init(
        active: [RecurringRuleListItem],
        ended: [RecurringRuleListItem]
    ) {
        self.active = active
        self.ended = ended
    }
}

/// Reads the rules (both scopes) as a list, with next dates computed for today.
public protocol GetRecurringRulesUseCase {
    func execute() async throws -> RecurringRuleList
    func execute(id: String) async throws -> RecurringRule?
}

/// Follows the recurring rules.
public protocol ObserveRecurringRulesUseCase {
    /// Streams the current list first, then the new one after every change, including changes from other devices.
    ///
    /// Next dates are computed when the rules change; a screen open across midnight reads
    /// ``GetRecurringRulesUseCase`` again. Each call starts its own stream, which ends when the task reading it is
    /// cancelled.
    func execute() -> AsyncStream<RecurringRuleList>
}

/// Creates or edits a rule from the Recurring form; never adds a transaction directly.
///
/// - The scope follows Create as (`RecurringRuleScopePolicy`: draft → private, automatic → shared),
///   whatever `rule.scope` says; a change moves the rule between this device and the document.
/// - A new rule generates from today (its creation day), so a start in the past isn't backfilled.
///   `createdBy` defaults to this member's sharing name.
/// - An edit changes future occurrences only: existing transactions and drafts stay. A change of the
///   schedule (frequency, interval, start) or of the payment the occurrence ids are made of (type,
///   amount, account, category) moves `generateFrom` to the next occurrence of the edited rule, so no
///   past day is generated again. An end date moved past today brings an ended rule back without
///   backfilling the days it was ended. Skipped days, `createdBy` and `createdAt` are kept.
public protocol SaveRecurringRuleUseCase {
    /// - Returns: the rule as saved.
    /// - Throws: `RecurringRuleValidationError`, or the store's error (a shared rule without an open
    ///   document fails with the storage's "document unavailable" error).
    @discardableResult
    func execute(rule: RecurringRule) async throws -> RecurringRule
}

/// Deletes a rule, its drafts waiting for review and this device's reminder settings for it.
///
/// Transactions it already added stay. Once the rule is deleted, a failure to delete its drafts or
/// reminder is only logged: the next generator run removes drafts whose rule is gone.
public protocol DeleteRecurringRuleUseCase {
    func execute(id: String) async throws
}
