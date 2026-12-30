import CoreDomain
import Foundation

/// What the Repeat sheet of Add, Edit and Copy transaction sets.
public struct RepeatSettings: Equatable, Sendable {
    // MARK: - Public Variables

    public var frequency: RecurrenceFrequency
    /// Repeat every `interval` units of `frequency`; 1 or more.
    public var interval: Int
    /// The last day an occurrence may fall on, inclusive; nil repeats forever.
    public var endDate: CalendarDay?
    /// "Create as: Transaction". Forces the transaction's account and amount and the shared scope; a
    /// draft rule is private (`RecurringRuleScopePolicy`).
    public var addAutomatically: Bool
    /// "Keep from this transaction: Account". Off saves a draft rule with Any account, and so Any
    /// amount too (an amount needs an account). Ignored for Create as Transaction, which always keeps it.
    public var keepsAccount: Bool
    /// "Keep from this transaction: Amount". Off saves a draft rule with Any amount. Only counts while
    /// `keepsAccount` is on; ignored for Create as Transaction, which always keeps it.
    public var keepsAmount: Bool
    /// "Keep from this transaction: Tags". Off saves the rule without tags (draft or automatic).
    public var keepsTags: Bool
    /// "Remind me on the due day".
    public var remindsOnDueDay: Bool
    /// Minutes after midnight, local time (`RecurringReminder.timeOfDayMinutes`).
    public var reminderTimeOfDayMinutes: Int

    // MARK: - Constructors

    public init(
        frequency: RecurrenceFrequency,
        interval: Int = 1,
        endDate: CalendarDay? = nil,
        addAutomatically: Bool = false,
        keepsAccount: Bool = true,
        keepsAmount: Bool = true,
        keepsTags: Bool = true,
        remindsOnDueDay: Bool = false,
        reminderTimeOfDayMinutes: Int = RecurringReminder.defaultTimeOfDayMinutes
    ) {
        self.frequency = frequency
        self.interval = interval
        self.endDate = endDate
        self.addAutomatically = addAutomatically
        self.keepsAccount = keepsAccount
        self.keepsAmount = keepsAmount
        self.keepsTags = keepsTags
        self.remindsOnDueDay = remindsOnDueDay
        self.reminderTimeOfDayMinutes = reminderTimeOfDayMinutes
    }
}

/// Which form the transaction with Repeat comes from.
public enum RepeatOrigin: Equatable, Sendable {
    /// A new transaction: it becomes the rule's first occurrence.
    case add
    /// A copy: a new transaction too, like `add`.
    case copy
    /// An existing transaction: it keeps its id, and the rule starts after it.
    case edit
}

/// What happened to the repeat after the transaction was saved.
public enum RepeatSaveOutcome {
    /// No rule was asked for or possible (a transfer, a split): the transaction alone was saved.
    case notApplicable
    case saved(RecurringRule)
    /// The transaction is saved, the rule isn't: the form says "Couldn't save the repeat".
    case ruleFailed(Error)
    /// The transaction and the rule are saved; this device's reminder setting isn't: the form says
    /// "Couldn't save the reminder" and still closes.
    case reminderFailed(rule: RecurringRule, error: Error)

    // MARK: - Public Variables

    /// The rule as saved, when it was.
    public var rule: RecurringRule? {
        switch self {
        case .saved(let rule), .reminderFailed(let rule, _): rule
        case .notApplicable, .ruleFailed: nil
        }
    }
}

/// The saved transaction and what happened to its repeat.
public struct SaveTransactionWithRepeatResult {
    // MARK: - Public Variables

    /// As saved: with Add and Copy its id is the occurrence id of its day.
    public let transaction: Transaction
    public let repeatOutcome: RepeatSaveOutcome

    // MARK: - Constructors

    public init(
        transaction: Transaction,
        repeatOutcome: RepeatSaveOutcome
    ) {
        self.transaction = transaction
        self.repeatOutcome = repeatOutcome
    }
}

/// Saves a transaction from Add, Edit or Copy with Repeat on, and creates its recurring rule.
///
/// The rule takes the transaction's type, category and name. Its account, amount and tags follow
/// `RepeatSettings`' Keep switches (an automatic rule always keeps the account and amount).
///
/// - Add and Copy: the transaction gets the occurrence id of its own day (`OccurrenceID`), the rule's
///   start, so no device generates that day again. The rule generates from today.
/// - Edit: the transaction keeps its id; the rule starts on its day and generates from the day after.
/// - Expense and income only: a transfer or a split is saved without a rule (`.notApplicable`).
/// - The transaction is saved first. When the rule (or the reminder setting) then fails, the
///   transaction stays, the failure is logged and tracked, and the outcome reports it.
public protocol SaveTransactionWithRepeatUseCase {
    /// - Throws: only when the transaction itself can't be saved (nothing is written then).
    func execute(
        transaction: Transaction,
        repeat settings: RepeatSettings,
        origin: RepeatOrigin
    ) async throws -> SaveTransactionWithRepeatResult
}
