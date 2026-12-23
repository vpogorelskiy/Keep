import Analytics
import CoreDomain
import Foundation
import RecurringApi
import TestSupport
import XCTest
@testable import Recurring

/// Listing, editing, deleting and moving rules, and their scopes.
@MainActor
final class RecurringRuleUseCasesTests: XCTestCase {
    private var deps: RecurringTestDeps!
    private let today = CalendarDay.day(2026, 11, 16)

    override func setUp() async throws {
        try await super.setUp()
        deps = RecurringTestDeps(today: today)
    }

    // MARK: - Scope policy (AC4)

    func testScopePolicy_followsCreateAs() {
        XCTAssertEqual(RecurringRuleScopePolicy.scope(addAutomatically: false), .private, "Draft: this iPhone only")
        XCTAssertEqual(RecurringRuleScopePolicy.scope(addAutomatically: true), .shared, "Transaction: the space")
    }

    // MARK: - List (AC3, AC8)

    func testList_activeByNextDate_thenEndedMostRecentFirst() async throws {
        deps.rules.rules = [
            .rent(id: "monthly", startDate: .day(2026, 1, 20)),
            .rent(id: "weekly", frequency: .weekly, startDate: .day(2026, 11, 2)),
            .rent(id: "ended-old", endDate: .day(2026, 6, 30)),
            .rent(id: "ended-new", endDate: .day(2026, 10, 31)),
            .rent(id: "newer-app", frequency: RecurrenceFrequency(storedValue: "hourly"))
        ]

        let list = try await GetRecurringRulesUseCaseImpl(deps: deps).execute()

        XCTAssertEqual(list.active.map(\.id), ["weekly", "monthly", "newer-app"])
        XCTAssertEqual(list.active.map(\.nextOccurrence), [today, .day(2026, 11, 20), nil])
        XCTAssertEqual(list.active.last?.status, .unsupported)
        XCTAssertEqual(list.ended.map(\.id), ["ended-new", "ended-old"])
        XCTAssertEqual(list.ended.map(\.status), [.ended, .ended])
        XCTAssertEqual(list.count, 5)
    }

    func testNextOccurrence_skipsSkippedDaysAndGenerateFrom() {
        let skipped = RecurringRule.rent(skippedDates: [today])
        let later = RecurringRule.rent(generateFrom: .day(2026, 12, 1))

        XCTAssertEqual(RecurringRuleListBuilder.nextOccurrence(of: skipped, today: today), .day(2026, 12, 16))
        XCTAssertEqual(RecurringRuleListBuilder.nextOccurrence(of: later, today: today), .day(2026, 12, 16))
    }

    func testObserve_mapsEveryChangeToTheList() async {
        var lists: [RecurringRuleList] = []
        let subscription = ObserveRecurringRulesUseCaseImpl(deps: deps).execute().sink { lists.append($0) }
        // The stream keeps only the newest value: sent before the first one is read, the change would replace it.
        await waitUntil { lists.count == 1 }

        deps.rules.subject.send([.rent()])

        await waitUntil { lists.count == 2 }
        XCTAssertEqual(lists.map(\.count), [0, 1])
        subscription.cancel()
    }

    // MARK: - Save (AC3, AC4, AC8)

    func testCreate_generatesFromToday_withThisMembersName_andTracks() async throws {
        let rule = RecurringRule(
            scope: .shared,
            type: .expense,
            amount: Amount(rawValue: 10_000),
            accountId: "acc-1",
            categoryId: "cat-1",
            description: "Gym",
            frequency: .monthly,
            startDate: .day(2026, 1, 1),
            addAutomatically: true
        )

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: rule)

        XCTAssertEqual(saved.generateFrom, today, "a start in the past isn't backfilled")
        XCTAssertEqual(saved.createdBy, "Anna")
        XCTAssertEqual(saved.scope, .shared, "Create as Transaction")
        XCTAssertEqual(deps.rules.rules, [saved])
        XCTAssertEqual(deps.recorder.events, [.entityCreated(.recurringRule)])
    }

    func testCreate_scopeFollowsCreateAs_whateverTheRuleSays() async throws {
        let sut = SaveRecurringRuleUseCaseImpl(deps: deps)

        let draftRule = try await sut.execute(rule: .rent(id: "d", scope: .shared))
        let automatic = try await sut.execute(rule: .rent(id: "a", scope: .private, addAutomatically: true))

        XCTAssertEqual(draftRule.scope, .private)
        XCTAssertEqual(automatic.scope, .shared)
        XCTAssertEqual(Set(deps.rules.rules.map { "\($0.id):\($0.scope.rawValue)" }), ["d:private", "a:shared"])
    }

    func testEdit_draftToTransaction_movesTheRuleToShared() async throws {
        let existing = RecurringRule.rent(scope: .private)
        deps.rules.rules = [existing]
        var edit = existing
        edit.addAutomatically = true

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)

        XCTAssertEqual(saved.scope, .shared)
        XCTAssertEqual(deps.rules.rules.map(\.scope), [.shared])
    }

    func testEdit_transactionToDraft_movesTheRuleToPrivate() async throws {
        let existing = RecurringRule.rent(scope: .shared, addAutomatically: true)
        deps.rules.rules = [existing]
        var edit = existing
        edit.addAutomatically = false

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)

        XCTAssertEqual(saved.scope, .private)
        XCTAssertEqual(deps.rules.rules.map(\.scope), [.private])
    }

    func testEdit_nameOnly_keepsGenerateFromAndHistory() async throws {
        let existing = RecurringRule.rent(generateFrom: .day(2026, 3, 1), skippedDates: [.day(2026, 4, 16)])
        deps.rules.rules = [existing]
        var edit = existing
        edit.description = "Flat"
        edit.skippedDates = []

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)

        XCTAssertEqual(saved.description, "Flat")
        XCTAssertEqual(saved.generateFrom, .day(2026, 3, 1), "a non-schedule edit doesn't reset it")
        XCTAssertEqual(saved.skippedDates, [.day(2026, 4, 16)])
        XCTAssertEqual(saved.createdBy, "Ben")
        XCTAssertEqual(saved.createdAt, existing.createdAt)
        XCTAssertEqual(deps.recorder.events, [.entityUpdated(.recurringRule)])
    }

    func testEdit_schedule_resetsGenerateFromToTheNextNewOccurrence() async throws {
        let existing = RecurringRule.rent(startDate: .day(2026, 1, 16))
        deps.rules.rules = [existing]
        var edit = existing
        edit.frequency = .weekly
        edit.startDate = .day(2026, 1, 20)

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)

        // The old rule was due today, so the new schedule starts after today: Tuesday 17 Nov.
        XCTAssertEqual(saved.generateFrom, .day(2026, 11, 17))
    }

    func testEdit_scheduleNotDueToday_startsWithTodayWhenTheNewScheduleHasIt() async throws {
        let existing = RecurringRule.rent(startDate: .day(2026, 1, 20))
        deps.rules.rules = [existing]
        var edit = existing
        edit.startDate = .day(2026, 1, 16)

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)

        XCTAssertEqual(saved.generateFrom, today)
    }

    func testEdit_amount_changesOccurrenceIds_soPastDaysAreNotGeneratedAgain() async throws {
        let existing = RecurringRule.rent(generateFrom: .day(2026, 3, 1))
        deps.rules.rules = [existing]
        var edit = existing
        edit.amount = Amount(rawValue: 9_500_000)

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)
        let report = await RecurringOccurrencesRunner(deps: deps).execute()

        XCTAssertEqual(saved.generateFrom, .day(2026, 12, 16))
        XCTAssertTrue(report.draftsCreated.isEmpty)
    }

    func testEdit_extendingAnEndedRule_bringsItBackWithoutBackfill() async throws {
        let existing = RecurringRule.rent(endDate: .day(2026, 8, 31), generateFrom: .day(2026, 1, 16))
        deps.rules.rules = [existing]
        var edit = existing
        edit.endDate = .day(2027, 12, 31)

        let saved = try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)
        let list = try await GetRecurringRulesUseCaseImpl(deps: deps).execute()

        XCTAssertEqual(saved.generateFrom, today)
        XCTAssertEqual(list.active.map(\.id), [existing.id])
        XCTAssertEqual(list.active.first?.nextOccurrence, today)
    }

    func testEdit_keepsExistingDraftsAndTransactions() async throws {
        let existing = RecurringRule.rent()
        deps.rules.rules = [existing]
        deps.drafts.drafts = [TransactionDraft(
            transaction: Transaction(id: "d1", type: .expense, fromAmount: 5, fromAccountId: "acc-1"),
            spokenText: "",
            recurrence: RecurrenceReference(ruleId: existing.id, occurrenceDay: today)
        )]
        var edit = existing
        edit.frequency = .yearly

        try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: edit)

        XCTAssertEqual(deps.drafts.drafts.map(\.id), ["d1"])
        XCTAssertTrue(deps.drafts.deletedRuleIds.isEmpty)
    }

    func testEdit_scopeChange_tracksIt() async throws {
        deps.rules.rules = [.rent(scope: .private)]

        try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: .rent(scope: .shared, addAutomatically: true))

        XCTAssertEqual(deps.recorder.events, [.entityUpdated(.recurringRule), .recurringRuleScopeChanged(to: .shared)])
    }

    func testSave_invalidRule_throws() async {
        do {
            try await SaveRecurringRuleUseCaseImpl(deps: deps).execute(rule: .rent(amount: nil, addAutomatically: true))
            XCTFail("expected a validation error")
        } catch {
            XCTAssertEqual(error as? RecurringRuleValidationError, .automaticRequiresAmount)
        }
        XCTAssertTrue(deps.recorder.events.isEmpty)
    }

    // MARK: - Delete (AC8)

    func testDelete_removesTheRuleItsDraftsAndReminder_keepsTransactions() async throws {
        deps.rules.rules = [.rent()]
        deps.reminders.reminders = [RecurringReminder(ruleId: "rule-1", isEnabled: true)]
        deps.store.transactions = [Transaction(id: "t1", type: .expense, fromAmount: 5, fromAccountId: "acc-1")]

        try await DeleteRecurringRuleUseCaseImpl(deps: deps).execute(id: "rule-1")

        XCTAssertTrue(deps.rules.rules.isEmpty)
        XCTAssertEqual(deps.drafts.deletedRuleIds, ["rule-1"])
        XCTAssertEqual(deps.reminders.deletedRuleIds, ["rule-1"])
        XCTAssertEqual(deps.store.transactions.map(\.id), ["t1"])
        XCTAssertEqual(deps.recorder.events, [.entityDeleted(.recurringRule)])
    }

    func testDelete_draftCleanupFails_stillSucceeds_andTracks() async throws {
        deps.rules.rules = [.rent()]
        deps.drafts.deleteByRuleError = NSError(domain: "store", code: 1)

        try await DeleteRecurringRuleUseCaseImpl(deps: deps).execute(id: "rule-1")

        XCTAssertTrue(deps.rules.rules.isEmpty)
        XCTAssertEqual(deps.reminders.deletedRuleIds, ["rule-1"])
        XCTAssertEqual(deps.recorder.errors.count, 1)
    }

    func testDelete_ruleDeleteFails_keepsDraftsAndReminder() async {
        deps.rules.rules = [.rent()]
        deps.rules.deleteError = NSError(domain: "document", code: 1)

        do {
            try await DeleteRecurringRuleUseCaseImpl(deps: deps).execute(id: "rule-1")
            XCTFail("expected the delete to fail")
        } catch {}

        XCTAssertTrue(deps.drafts.deletedRuleIds.isEmpty)
        XCTAssertTrue(deps.reminders.deletedRuleIds.isEmpty)
    }
}
