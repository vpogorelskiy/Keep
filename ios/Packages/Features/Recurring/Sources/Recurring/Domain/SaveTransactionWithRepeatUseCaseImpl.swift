import Analytics
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi
import TransactionsApi

public protocol SaveTransactionWithRepeatUseCaseImplDeps {
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var createTransactionUseCase: CreateTransactionUseCase { get }
    var updateTransactionUseCase: UpdateTransactionUseCase { get }
    var recurringRuleRepository: RecurringRuleRepository { get }
    var recurringReminderRepository: RecurringReminderRepository { get }
    var clock: RecurringClock { get }
    var analytics: any AnalyticsService { get }
    var currentUserName: String? { get }
    /// Whether the transaction with `id` was deleted in the document (tombstoned): the document
    /// refuses writes to such an id.
    func isTransactionDeleted(id: String) async throws -> Bool
}

public struct SaveTransactionWithRepeatUseCaseImpl: SaveTransactionWithRepeatUseCase {
    public typealias Deps = SaveTransactionWithRepeatUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(
        transaction: Transaction,
        repeat settings: RepeatSettings,
        origin: RepeatOrigin
    ) async throws -> SaveTransactionWithRepeatResult {
        guard var rule = makeRule(from: transaction, settings: settings, origin: origin) else {
            try await save(transaction, origin: origin)
            return SaveTransactionWithRepeatResult(transaction: transaction, repeatOutcome: .notApplicable)
        }
        let saved: Transaction
        switch origin {
        case .add, .copy:
            // The first occurrence: no device generates its day again.
            let occurrenceId = rule.occurrenceId(on: rule.startDate)
            if try await deps.isTransactionDeleted(id: occurrenceId) {
                // The document would silently refuse the write and the transaction would be lost: it
                // gets its own id, and the day is skipped so it isn't drafted again either.
                Logger.shared.info("[SaveTransactionWithRepeat] Occurrence id \(occurrenceId) was deleted before: saving under a new id and skipping \(rule.startDate)")
                saved = transaction.withId(UUID().uuidString)
                rule.skippedDates.insert(rule.startDate)
            } else {
                saved = transaction.withId(occurrenceId)
            }
        case .edit:
            saved = transaction
        }
        try await save(saved, origin: origin)
        return SaveTransactionWithRepeatResult(transaction: saved, repeatOutcome: await saveRepeat(rule, settings: settings))
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - Private Methods

private extension SaveTransactionWithRepeatUseCaseImpl {
    /// The rule `settings` describe for `transaction`; nil for a transfer or a split, which can't repeat.
    func makeRule(
        from transaction: Transaction,
        settings: RepeatSettings,
        origin: RepeatOrigin
    ) -> RecurringRule? {
        guard let type = RecurringRuleType(transactionType: transaction.type),
              transaction.groupId == nil
        else {
            Logger.shared.info("[SaveTransactionWithRepeat] \(transaction.type.rawValue) or split \(transaction.id): saved without a rule")
            return nil
        }
        let start = CalendarDay(transaction.date, in: deps.clock.calendar)
        let isIncome = type == .income
        // An automatic rule can't ask for its account or amount; an amount needs an account (its currency).
        let keepsAccount = settings.addAutomatically || settings.keepsAccount
        let keepsAmount = keepsAccount && (settings.addAutomatically || settings.keepsAmount)
        let transactionAccountId = isIncome ? transaction.toAccountId : transaction.fromAccountId
        let now = deps.clock.now
        return RecurringRule(
            scope: RecurringRuleScopePolicy.scope(addAutomatically: settings.addAutomatically),
            type: type,
            amount: keepsAmount ? (isIncome ? transaction.toAmount : transaction.fromAmount) : nil,
            accountId: keepsAccount && !transactionAccountId.isEmpty ? transactionAccountId : nil,
            // The forms don't save an expense or income without a category; if one gets here, the
            // rule's validation refuses it and the outcome reports the repeat as not saved.
            categoryId: transaction.categoryId ?? "",
            description: transaction.description ?? "",
            tags: settings.keepsTags ? transaction.tags : [],
            createdBy: deps.currentUserName,
            frequency: settings.frequency,
            interval: settings.interval,
            startDate: start,
            endDate: settings.endDate,
            // Add/Copy: from the creation day, so an older date isn't backfilled. Edit: after the
            // edited transaction, which stands for its own day, and never before today, so editing
            // an old transaction doesn't create catch-up drafts either.
            generateFrom: origin == .edit ? max(start.adding(days: 1), deps.clock.today) : deps.clock.today,
            addAutomatically: settings.addAutomatically,
            createdAt: now,
            updatedAt: now
        )
    }

    /// Saves the transaction as the form would. A new one whose occurrence id already exists (an
    /// identical payment on the same day, an accepted merge) updates it instead of failing.
    func save(
        _ transaction: Transaction,
        origin: RepeatOrigin
    ) async throws {
        switch origin {
        case .edit:
            try await deps.updateTransactionUseCase.execute(transaction: transaction)
        case .add, .copy:
            let existing = try await deps.getTransactionsUseCase.execute(ids: [transaction.id])
            if existing.isEmpty {
                try await deps.createTransactionUseCase.execute(transaction: transaction)
            } else {
                Logger.shared.info("[SaveTransactionWithRepeat] \(transaction.id) already exists (same payment, same day): updating it")
                try await deps.updateTransactionUseCase.execute(transaction: transaction)
            }
        }
    }

    /// Saves the rule and this device's reminder setting; the transaction is already saved, so
    /// failures are reported, not thrown.
    func saveRepeat(
        _ rule: RecurringRule,
        settings: RepeatSettings
    ) async -> RepeatSaveOutcome {
        do {
            try await deps.recurringRuleRepository.saveRule(rule)
        } catch {
            Logger.shared.error("[SaveTransactionWithRepeat] Transaction saved, but its rule wasn't: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .save)
            return .ruleFailed(error)
        }
        deps.analytics.track(.entityCreated(.recurringRule))
        guard settings.remindsOnDueDay else { return .saved(rule) }
        do {
            try await deps.recurringReminderRepository.saveReminder(RecurringReminder(
                ruleId: rule.id,
                isEnabled: true,
                timeOfDayMinutes: settings.reminderTimeOfDayMinutes
            ))
        } catch {
            Logger.shared.error("[SaveTransactionWithRepeat] Rule \(rule.id) saved, but its reminder setting wasn't: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .save)
            return .reminderFailed(rule: rule, error: error)
        }
        return .saved(rule)
    }
}
