import Analytics
import CombineCompat
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi

// MARK: - Get / observe

public protocol GetRecurringRulesUseCaseImplDeps {
    var recurringRuleRepository: RecurringRuleRepository { get }
    var clock: RecurringClock { get }
}

public struct GetRecurringRulesUseCaseImpl: GetRecurringRulesUseCase {
    public typealias Deps = GetRecurringRulesUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute() async throws -> RecurringRuleList {
        let rules = try await deps.recurringRuleRepository.getRules()
        return RecurringRuleListBuilder.list(of: rules, today: deps.clock.today)
    }

    public func execute(id: String) async throws -> RecurringRule? {
        try await deps.recurringRuleRepository.getRule(id: id)
    }

    // MARK: - Private Variables

    private let deps: Deps
}

public struct ObserveRecurringRulesUseCaseImpl: ObserveRecurringRulesUseCase {
    public typealias Deps = GetRecurringRulesUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute() -> AnyPublisher<RecurringRuleList, Never> {
        let clock = deps.clock
        let repository = deps.recurringRuleRepository
        // TODO(KEEP-134): return the stream once the view models read it with `for await`.
        return AnyPublisher.following { repository.rulesUpdates() }
            .map { RecurringRuleListBuilder.list(of: $0, today: clock.today) }
            .eraseToAnyPublisher()
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - Save

public protocol SaveRecurringRuleUseCaseImplDeps {
    var recurringRuleRepository: RecurringRuleRepository { get }
    var clock: RecurringClock { get }
    var analytics: any AnalyticsService { get }
    var currentUserName: String? { get }
}

public struct SaveRecurringRuleUseCaseImpl: SaveRecurringRuleUseCase {
    public typealias Deps = SaveRecurringRuleUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    @discardableResult
    public func execute(rule input: RecurringRule) async throws -> RecurringRule {
        let today = deps.clock.today
        var rule = input
        // Create as decides the scope: an edit that changes it moves the rule (private ↔ shared).
        rule.scope = RecurringRuleScopePolicy.scope(addAutomatically: input.addAutomatically)
        rule.updatedAt = deps.clock.now
        let existing = try await deps.recurringRuleRepository.getRule(id: input.id)
        if let existing {
            rule = RecurringRuleEdit.applying(rule, to: existing, today: today)
        } else {
            rule.generateFrom = today
            rule.createdBy = input.createdBy ?? deps.currentUserName
        }
        try await deps.recurringRuleRepository.saveRule(rule)
        if let existing {
            deps.analytics.track(.entityUpdated(.recurringRule))
            if existing.scope != rule.scope {
                deps.analytics.track(.recurringRuleScopeChanged(to: AnalyticsRecurringRuleScope(rule.scope)))
            }
        } else {
            deps.analytics.track(.entityCreated(.recurringRule))
        }
        return rule
    }

    // MARK: - Private Variables

    private let deps: Deps
}

/// Edit semantics of a saved rule ("future occurrences only").
enum RecurringRuleEdit {
    // MARK: - Public Methods

    /// `edit` as it is saved over `existing`: `existing`'s `createdAt`, `createdBy` and skipped days,
    /// and the `generateFrom` that keeps past days from being generated again.
    static func applying(
        _ edit: RecurringRule,
        to existing: RecurringRule,
        today: CalendarDay
    ) -> RecurringRule {
        let changesOccurrences = edit.frequency != existing.frequency
            || edit.interval != existing.interval
            || edit.startDate != existing.startDate
            || changesOccurrenceIds(edit, existing)
        var generateFrom = existing.generateFrom
        if changesOccurrences {
            generateFrom = firstNewOccurrence(of: edit, replacing: existing, today: today)
        } else if existing.isEnded(asOf: today), !edit.isEnded(asOf: today) {
            // Brought back by a later end date: not the days it was ended.
            generateFrom = max(existing.generateFrom, today)
        }
        return RecurringRule(
            id: existing.id,
            scope: edit.scope,
            type: edit.type,
            amount: edit.amount,
            accountId: edit.accountId,
            categoryId: edit.categoryId,
            description: edit.description,
            tags: edit.tags,
            createdBy: existing.createdBy,
            frequency: edit.frequency,
            interval: edit.interval,
            startDate: edit.startDate,
            endDate: edit.endDate,
            generateFrom: generateFrom,
            addAutomatically: edit.addAutomatically,
            skippedDates: existing.skippedDates,
            createdAt: existing.createdAt,
            updatedAt: edit.updatedAt
        )
    }
}

// MARK: - Delete

public protocol DeleteRecurringRuleUseCaseImplDeps {
    var recurringRuleRepository: RecurringRuleRepository { get }
    var draftRepository: DraftRepository { get }
    var recurringReminderRepository: RecurringReminderRepository { get }
    var analytics: any AnalyticsService { get }
}

public struct DeleteRecurringRuleUseCaseImpl: DeleteRecurringRuleUseCase {
    public typealias Deps = DeleteRecurringRuleUseCaseImplDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func execute(id: String) async throws {
        try await deps.recurringRuleRepository.deleteRule(id: id)
        deps.analytics.track(.entityDeleted(.recurringRule))
        // The rule is gone: what's left only needs cleaning up, so a failure doesn't fail the delete.
        do {
            try await deps.draftRepository.deleteDrafts(recurringRuleId: id)
        } catch {
            // The next reconcile deletes drafts whose rule is gone.
            Logger.shared.error("[DeleteRecurringRule] Rule \(id) deleted, but its drafts weren't: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .delete)
        }
        do {
            try await deps.recurringReminderRepository.deleteReminder(ruleId: id)
        } catch {
            // The next reconcile deletes reminder settings whose rule is gone.
            Logger.shared.error("[DeleteRecurringRule] Rule \(id) deleted, but its reminder setting wasn't: \(error)")
            deps.analytics.trackError(layer: .domain, error: error, entityType: .recurringRule, operation: .delete)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
}

// MARK: - Analytics

extension AnalyticsRecurringRuleScope {
    init(_ scope: RecurringRule.Scope) {
        switch scope {
        case .private: self = .private
        case .shared: self = .shared
        }
    }
}

// MARK: - Private Methods

private extension RecurringRuleEdit {
    /// Occurrence ids are made of the payment (`OccurrenceID`): changing it would make every past due
    /// day look new.
    static func changesOccurrenceIds(
        _ edit: RecurringRule,
        _ existing: RecurringRule
    ) -> Bool {
        edit.type != existing.type
            || edit.amount != existing.amount
            || edit.accountId != existing.accountId
            || edit.categoryId != existing.categoryId
    }

    /// The first occurrence of the edited schedule from today on.
    ///
    /// Or from tomorrow when the old rule was already due today (today's occurrence was made, or is about to
    /// be, under the old rule).
    static func firstNewOccurrence(
        of edit: RecurringRule,
        replacing existing: RecurringRule,
        today: CalendarDay
    ) -> CalendarDay {
        let oldIsDueToday = existing.generateFrom <= today
            && existing.schedule?.nextOccurrence(onOrAfter: today) == today
        let from = max(oldIsDueToday ? today.adding(days: 1) : today, edit.startDate)
        return edit.schedule?.nextOccurrence(onOrAfter: from) ?? from
    }
}

// MARK: - Reminder settings

public struct GetRecurringReminderUseCaseImpl: GetRecurringReminderUseCase {
    // MARK: - Constructors

    public init(repository: RecurringReminderRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(ruleId: String) async throws -> RecurringReminder? {
        try await repository.getReminder(ruleId: ruleId)
    }

    // MARK: - Private Variables

    private let repository: RecurringReminderRepository
}

public struct SaveRecurringReminderUseCaseImpl: SaveRecurringReminderUseCase {
    // MARK: - Constructors

    public init(repository: RecurringReminderRepository) {
        self.repository = repository
    }

    // MARK: - Public Methods

    public func execute(reminder: RecurringReminder) async throws {
        try await repository.saveReminder(reminder)
    }

    // MARK: - Private Variables

    private let repository: RecurringReminderRepository
}
