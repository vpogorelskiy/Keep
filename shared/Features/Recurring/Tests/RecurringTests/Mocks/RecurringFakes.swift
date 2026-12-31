import Analytics
import CoreDomain
import CoreUtilities
import Foundation
@testable import Recurring
import RecurringApi
import StorageApi
import TestSupport
import TransactionsApi

// In-memory stand-ins for the recurring-rule tests. Calls arrive one at a time (the
// runner serializes them), so they keep plain state.

/// Rules of both scopes, like `RecurringRuleRepositorySQLiteImpl` without the document.
final class FakeRecurringRuleRepository: RecurringRuleRepository {
    var rules: [RecurringRule] = []
    var saveError: Error?
    var deleteError: Error?
    var skipError: Error?
    var readError: Error?
    /// Runs after `getRules` took its snapshot: stands in for work another task does meanwhile.
    var afterRead: (() -> Void)?
    /// Ids reported as left in both tables by an interrupted move.
    var leftoverPrivateCopies: [String] = []
    private(set) var savedRules: [RecurringRule] = []
    private(set) var deletedIds: [String] = []
    let subject = ValueBroadcast<[RecurringRule]>([])

    func rulesUpdates() -> AsyncStream<[RecurringRule]> { subject.updates() }

    func getRules() async throws -> [RecurringRule] {
        if let readError { throw readError }
        let snapshot = rules
        afterRead?()
        return snapshot
    }
    func getRule(id: String) async throws -> RecurringRule? { rules.first { $0.id == id } }

    func saveRule(_ rule: RecurringRule) async throws {
        if let saveError { throw saveError }
        try rule.validate()
        savedRules.append(rule)
        rules.removeAll { $0.id == rule.id }
        rules.append(rule)
    }

    func deleteRule(id: String) async throws {
        if let deleteError { throw deleteError }
        deletedIds.append(id)
        rules.removeAll { $0.id == id }
    }

    func addSkippedDay(
        _ day: CalendarDay,
        toRuleId id: String
    ) async throws {
        if let skipError { throw skipError }
        guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
        rules[index].skippedDates.insert(day)
    }

    func deleteAllPrivateRules() async throws {
        rules.removeAll { $0.scope == .private }
    }

    func deleteLeftoverPrivateCopies() async throws -> [String] {
        let removed = leftoverPrivateCopies
        leftoverPrivateCopies = []
        return removed
    }
}

final class FakeDraftRepository: DraftRepository {
    var drafts: [TransactionDraft] = []
    var saveError: Error?
    var deleteError: Error?
    var deleteByRuleError: Error?
    /// Runs after `getDrafts` took its snapshot: stands in for work another task does meanwhile.
    var afterRead: (() -> Void)?
    private(set) var savedDrafts: [TransactionDraft] = []
    private(set) var deletedIds: [String] = []
    private(set) var deletedRuleIds: [String] = []

    func draftsUpdates() -> AsyncStream<[TransactionDraft]> { .just(drafts) }

    func getDrafts() async throws -> [TransactionDraft] {
        let snapshot = drafts
        afterRead?()
        return snapshot
    }
    func getDraft(id: String) async throws -> TransactionDraft? { drafts.first { $0.id == id } }

    func saveDraft(_ draft: TransactionDraft) async throws {
        if let saveError { throw saveError }
        // Yield like a real store write, so overlapping runs would interleave here.
        await Task.yield()
        savedDrafts.append(draft)
        drafts.removeAll { $0.id == draft.id }
        drafts.append(draft)
    }

    func updatePendingDraft(_ draft: TransactionDraft) async throws -> Bool { false }

    func deleteDraft(id: String) async throws {
        if let deleteError { throw deleteError }
        deletedIds.append(id)
        drafts.removeAll { $0.id == id }
    }

    func deleteDrafts(recurringRuleId: String) async throws {
        if let deleteByRuleError { throw deleteByRuleError }
        deletedRuleIds.append(recurringRuleId)
        drafts.removeAll { $0.recurrence?.ruleId == recurringRuleId }
    }

    func deleteAllDrafts() async throws {
        drafts = []
    }
}

final class FakeReminderRepository: RecurringReminderRepository {
    var reminders: [RecurringReminder] = []
    var saveError: Error?
    var deleteError: Error?
    var readError: Error?
    private(set) var deletedRuleIds: [String] = []
    let subject = ValueBroadcast<[RecurringReminder]>([])

    func remindersUpdates() -> AsyncStream<[RecurringReminder]> { subject.updates() }

    func getReminders() async throws -> [RecurringReminder] {
        if let readError { throw readError }
        return reminders
    }
    func getReminder(ruleId: String) async throws -> RecurringReminder? { reminders.first { $0.ruleId == ruleId } }

    func saveReminder(_ reminder: RecurringReminder) async throws {
        if let saveError { throw saveError }
        reminders.removeAll { $0.ruleId == reminder.ruleId }
        reminders.append(reminder)
    }

    func deleteReminder(ruleId: String) async throws {
        if let deleteError { throw deleteError }
        deletedRuleIds.append(ruleId)
        reminders.removeAll { $0.ruleId == ruleId }
    }

    func deleteAllReminders() async throws {
        reminders = []
    }
}

/// Saved transactions and tombstones, shared by the transaction use case fakes below.
final class FakeTransactionStore {
    var transactions: [Transaction] = []
    /// Ids deleted in the document.
    var tombstones: Set<String> = []
    var createError: Error?
    var lookupError: Error?
    private(set) var created: [Transaction] = []
    private(set) var updated: [Transaction] = []

    func create(_ transaction: Transaction) throws {
        if let createError { throw createError }
        try Self.validateNonDraft(transaction)
        created.append(transaction)
        transactions.append(transaction)
    }

    func update(_ transaction: Transaction) {
        updated.append(transaction)
        transactions.removeAll { $0.id == transaction.id }
        transactions.append(transaction)
    }
}

// MARK: - Private Methods

private extension FakeTransactionStore {
    /// What `CreateTransactionUseCaseImpl` refuses for an expense or income (the generator's only
    /// types): no amount or no account.
    static func validateNonDraft(_ transaction: Transaction) throws {
        guard !transaction.isDraft else { return }
        switch transaction.type {
        case .expense, .transfer:
            guard transaction.fromAmount != 0 else { throw TransactionError.invalidAmount }
            guard !transaction.fromAccountId.isEmpty else { throw TransactionError.invalidAccount }
        case .income:
            guard transaction.toAmount != 0 else { throw TransactionError.invalidAmount }
            guard !transaction.toAccountId.isEmpty else { throw TransactionError.invalidAccount }
        }
    }
}

struct FakeGetTransactions: GetTransactionsUseCase {
    let store: FakeTransactionStore

    func execute(predicates: [TransactionPredicate]) async throws -> [Transaction] { store.transactions }

    func execute(ids: [String]) async throws -> [Transaction] {
        if let error = store.lookupError { throw error }
        return store.transactions.filter { ids.contains($0.id) }
    }
}

struct FakeCreateTransaction: CreateTransactionUseCase {
    let store: FakeTransactionStore

    func execute(transaction: Transaction) async throws {
        try store.create(transaction)
    }
}

struct FakeUpdateTransaction: UpdateTransactionUseCase {
    let store: FakeTransactionStore

    func execute(transaction: Transaction) async throws {
        store.update(transaction)
    }
}

final class RecurringAnalyticsRecorder: AnalyticsService, @unchecked Sendable {
    private(set) var events: [AnalyticsEvent] = []
    private(set) var errors: [Error] = []
    private(set) var errorMetadata: [[String: String]] = []

    var eventNames: [String] { events.map(\.name) }

    func track(_ event: AnalyticsEvent) { events.append(event) }
    func recordError(_ error: Error, metadata: [String: String]) {
        errors.append(error)
        errorMetadata.append(metadata)
    }
    func setCollectionEnabled(_ enabled: Bool) {}
}

struct FixedRecurringClock: RecurringClock {
    var now: Date
    var calendar: Calendar

    /// Noon of `day` in UTC.
    init(_ day: CalendarDay) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        self.calendar = calendar
        now = day.startDate(in: calendar).addingTimeInterval(12 * 3_600)
    }
}

/// Every dependency of the recurring use cases, backed by the fakes above.
final class RecurringTestDeps:
    RecurringOccurrencesRunnerDeps,
    SaveRecurringRuleUseCaseImplDeps,
    GetRecurringRulesUseCaseImplDeps,
    DeleteRecurringRuleUseCaseImplDeps,
    SaveTransactionWithRepeatUseCaseImplDeps {
    let rules = FakeRecurringRuleRepository()
    let drafts = FakeDraftRepository()
    let reminders = FakeReminderRepository()
    let store = FakeTransactionStore()
    let recorder = RecurringAnalyticsRecorder()
    var clockValue: FixedRecurringClock
    var userName: String? = "Anna"
    var documentAvailable = true
    var existingAccountIds: Set<String> = ["acc-1", "acc-2"]
    var existingCategoryIds: Set<String> = ["cat-1", "cat-2"]
    var deletedCheckError: Error?

    init(today: CalendarDay) {
        clockValue = FixedRecurringClock(today)
    }

    var recurringRuleRepository: RecurringRuleRepository { rules }
    var recurringReminderRepository: RecurringReminderRepository { reminders }
    var draftRepository: DraftRepository { drafts }
    var getTransactionsUseCase: GetTransactionsUseCase { FakeGetTransactions(store: store) }
    var createTransactionUseCase: CreateTransactionUseCase { FakeCreateTransaction(store: store) }
    var updateTransactionUseCase: UpdateTransactionUseCase { FakeUpdateTransaction(store: store) }
    var clock: RecurringClock { clockValue }
    var analytics: any AnalyticsService { recorder }
    var currentUserName: String? { userName }
    var isDocumentAvailable: Bool { documentAvailable }

    func isTransactionDeleted(id: String) async throws -> Bool {
        if let deletedCheckError { throw deletedCheckError }
        return store.tombstones.contains(id)
    }

    func accountIds() async throws -> Set<String> { existingAccountIds }
    func categoryIds() async throws -> Set<String> { existingCategoryIds }
}

extension CalendarDay {
    /// A day known to be valid, for tests.
    static func day(
        _ year: Int,
        _ month: Int,
        _ day: Int
    ) -> CalendarDay {
        guard let value = CalendarDay(year: year, month: month, day: day) else {
            preconditionFailure("not a day: \(year)-\(month)-\(day)")
        }
        return value
    }
}

extension RecurringRule {
    /// A monthly rent rule: 900.00 from acc-1 in cat-1, from 16 Jan 2026. `scope` defaults to the one
    /// Create as gives: shared for `addAutomatically`, else private.
    static func rent(
        id: String = "rule-1",
        scope: RecurringRule.Scope? = nil,
        accountId: String? = "acc-1",
        categoryId: String = "cat-1",
        amount: Amount? = Amount(rawValue: 9_000_000),
        frequency: RecurrenceFrequency = .monthly,
        startDate: CalendarDay = .day(2026, 1, 16),
        endDate: CalendarDay? = nil,
        generateFrom: CalendarDay? = nil,
        addAutomatically: Bool = false,
        skippedDates: Set<CalendarDay> = []
    ) -> RecurringRule {
        RecurringRule(
            id: id,
            scope: scope ?? RecurringRuleScopePolicy.scope(addAutomatically: addAutomatically),
            type: .expense,
            amount: amount,
            accountId: accountId,
            categoryId: categoryId,
            description: "Rent",
            tags: ["home"],
            createdBy: "Ben",
            frequency: frequency,
            startDate: startDate,
            endDate: endDate,
            generateFrom: generateFrom,
            addAutomatically: addAutomatically,
            skippedDates: skippedDates,
            createdAt: Date(timeIntervalSince1970: 1_768_557_600),
            updatedAt: Date(timeIntervalSince1970: 1_768_557_600)
        )
    }
}
