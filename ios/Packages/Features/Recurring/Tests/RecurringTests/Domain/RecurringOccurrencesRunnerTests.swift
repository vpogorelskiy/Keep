import CoreDomain
import Foundation
import RecurringApi
import StorageApi
import XCTest
@testable import Recurring

/// The generator and the reconcile.
@MainActor
final class RecurringOccurrencesRunnerTests: XCTestCase {
    private var deps: RecurringTestDeps!
    private var sut: RecurringOccurrencesRunner!
    private let today = CalendarDay.day(2026, 11, 16)

    override func setUp() async throws {
        try await super.setUp()
        deps = RecurringTestDeps(today: today)
        sut = RecurringOccurrencesRunner(deps: deps)
    }

    // MARK: - Generate

    func testDraftSkippedWhileTheRunReads_isNotDraftedAgain() async {
        let rule = RecurringRule.rent(generateFrom: today)
        let draft = recurringDraft(of: rule, on: today)
        deps.rules.rules = [rule]
        deps.drafts.drafts = [draft]
        // The user skips the draft between the run's two reads, whichever comes first (a skip writes
        // the rule's skipped day, then deletes the draft).
        let rules = deps.rules
        let drafts = deps.drafts
        let day = today
        let skip = {
            guard rules.rules[0].skippedDates.insert(day).inserted else { return }
            drafts.drafts.removeAll()
        }
        rules.afterRead = skip
        drafts.afterRead = skip

        let report = await sut.execute()

        XCTAssertEqual(rules.rules.first?.skippedDates, [today], "the skip ran")
        XCTAssertTrue(report.draftsCreated.isEmpty, "the skipped draft came back")
        XCTAssertTrue(deps.drafts.drafts.isEmpty)
    }

    func testCancelledRead_stopsTheRun_withoutTrackingAnError() async {
        deps.rules.rules = [.rent(generateFrom: today)]
        deps.rules.readError = CancellationError()

        let report = await sut.execute()

        XCTAssertTrue(report.wasCancelled)
        XCTAssertTrue(report.draftsCreated.isEmpty)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testCancelledDeletedCheck_stopsTheRun_withoutTrackingAnError() async {
        deps.rules.rules = [.rent(generateFrom: today)]
        deps.deletedCheckError = CancellationError()

        let report = await sut.execute()

        XCTAssertTrue(report.wasCancelled)
        XCTAssertEqual(report.failedOccurrences, 0)
        XCTAssertTrue(deps.drafts.drafts.isEmpty)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testCancelledDraftSave_stopsTheRun_withoutTrackingAnError() async {
        deps.rules.rules = [.rent(generateFrom: .day(2026, 9, 16))]
        deps.drafts.saveError = CancellationError()

        let report = await sut.execute()

        XCTAssertTrue(report.wasCancelled)
        XCTAssertEqual(report.failedOccurrences, 0)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
        XCTAssertEqual(deps.drafts.savedDrafts.count, 0)
    }

    func testCancelledAutomaticSave_stopsTheRun_withoutTrackingAnError() async {
        deps.rules.rules = [.rent(scope: .shared, generateFrom: .day(2026, 9, 16), addAutomatically: true)]
        deps.store.createError = CancellationError()

        let report = await sut.execute()

        XCTAssertTrue(report.wasCancelled)
        XCTAssertTrue(report.draftsCreated.isEmpty, "a cancelled save isn't a validation failure: no fallback draft")
        XCTAssertEqual(deps.store.created.count, 0)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testCancelledReminderCleanup_reportsTheRunCancelled_withoutTrackingAnError() async {
        deps.reminders.reminders = [RecurringReminder(ruleId: "gone", isEnabled: true)]
        deps.reminders.readError = CancellationError()

        let report = await sut.execute()

        XCTAssertTrue(report.wasCancelled)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testUnsupportedRules_areNotGenerated() async throws {
        var json = try XCTUnwrap(try JSONSerialization.jsonObject(with: JSONEncoder().encode(RecurringRule.rent(generateFrom: today))) as? [String: Any])
        json["startDate"] = "someday"
        let unreadable = try JSONDecoder().decode(RecurringRule.self, from: JSONSerialization.data(withJSONObject: json))
        var tooLong = RecurringRule.rent(id: "rule-2", accountId: "acc-2", generateFrom: today)
        tooLong.interval = 1_000
        deps.rules.rules = [unreadable, tooLong]

        let report = await sut.execute()

        XCTAssertTrue(report.draftsCreated.isEmpty)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testDraftRule_createsADraftWithTheOccurrenceIdAndReference() async throws {
        let rule = RecurringRule.rent(generateFrom: today)
        deps.rules.rules = [rule]

        let report = await sut.execute()

        let draft = try XCTUnwrap(deps.drafts.drafts.first)
        XCTAssertEqual(report.draftsCreated, [rule.occurrenceId(on: today)])
        XCTAssertEqual(draft.id, rule.occurrenceId(on: today))
        XCTAssertEqual(draft.recurrence, RecurrenceReference(ruleId: rule.id, occurrenceDay: today))
        XCTAssertTrue(draft.transaction.isDraft)
        XCTAssertEqual(draft.transaction.fromAmount, Amount(rawValue: 9_000_000))
        XCTAssertEqual(draft.transaction.fromAccountId, "acc-1")
        XCTAssertEqual(draft.transaction.categoryId, "cat-1")
        XCTAssertEqual(draft.transaction.description, "Rent")
        XCTAssertEqual(draft.transaction.tags, ["home"])
        XCTAssertEqual(draft.transaction.createdBy, "Anna", "the member who confirms it")
        XCTAssertEqual(draft.transaction.date, dateAtTenUTC(today), "the day, at the rule's time of day")
        XCTAssertTrue(deps.store.created.isEmpty)
        XCTAssertEqual(deps.recorder.events.last, .recurringOccurrenceCreated(as: .draft))
    }

    func testIncomeRule_putsTheAmountOnTheReceivingSide() async throws {
        var rule = RecurringRule.rent(generateFrom: today)
        rule.type = .income
        deps.rules.rules = [rule]

        await sut.execute()

        let transaction = try XCTUnwrap(deps.drafts.drafts.first?.transaction)
        XCTAssertEqual(transaction.type, .income)
        XCTAssertEqual(transaction.toAmount, Amount(rawValue: 9_000_000))
        XCTAssertEqual(transaction.toAccountId, "acc-1")
        XCTAssertEqual(transaction.fromAmount, .zero)
        XCTAssertEqual(transaction.fromAccountId, "")
    }

    func testAutomaticRule_createsATransactionWithTheRulesCreator() async throws {
        let rule = RecurringRule.rent(scope: .shared, generateFrom: today, addAutomatically: true)
        deps.rules.rules = [rule]

        let report = await sut.execute()

        let transaction = try XCTUnwrap(deps.store.created.first)
        XCTAssertEqual(report.transactionsCreated, [rule.occurrenceId(on: today)])
        XCTAssertEqual(transaction.id, rule.occurrenceId(on: today))
        XCTAssertFalse(transaction.isDraft)
        XCTAssertEqual(transaction.createdBy, "Ben", "identical content on every device")
        XCTAssertEqual(transaction.createdAt, dateAtTenUTC(today))
        XCTAssertTrue(deps.drafts.drafts.isEmpty)
        XCTAssertEqual(deps.recorder.events.last, .recurringOccurrenceCreated(as: .transaction))
    }

    func testAutomaticRule_accountGone_fallsBackToADraft() async throws {
        let rule = RecurringRule.rent(scope: .shared, generateFrom: today, addAutomatically: true)
        deps.rules.rules = [rule]
        deps.existingAccountIds = []

        let report = await sut.execute()

        XCTAssertTrue(deps.store.created.isEmpty)
        XCTAssertEqual(report.draftsCreated, [rule.occurrenceId(on: today)])
        XCTAssertEqual(deps.drafts.drafts.first?.transaction.fromAmount, Amount(rawValue: 9_000_000))
        XCTAssertEqual(report.failedOccurrences, 0, "a fallback isn't a failure")
        XCTAssertEqual(deps.recorder.events.last, .recurringOccurrenceCreated(as: .draftFallback))
    }

    func testAutomaticRule_categoryGone_fallsBackToADraft() async {
        deps.rules.rules = [.rent(scope: .shared, generateFrom: today, addAutomatically: true)]
        deps.existingCategoryIds = []

        let report = await sut.execute()

        XCTAssertTrue(deps.store.created.isEmpty)
        XCTAssertEqual(report.draftsCreated.count, 1)
    }

    func testAnyAmountRule_createsADraftWithoutAmount() async throws {
        deps.rules.rules = [.rent(amount: nil, generateFrom: today)]

        await sut.execute()

        let draft = try XCTUnwrap(deps.drafts.drafts.first)
        XCTAssertEqual(draft.transaction.fromAmount, .zero)
        XCTAssertEqual(draft.id, OccurrenceID.make(day: today, type: .expense, amount: nil, accountId: "acc-1", categoryId: "cat-1"))
    }

    func testAnyAccountRule_createsADraftWithoutAccountOrAmount() async throws {
        deps.rules.rules = [.rent(accountId: nil, amount: nil, generateFrom: today)]

        await sut.execute()

        let draft = try XCTUnwrap(deps.drafts.drafts.first)
        XCTAssertEqual(draft.transaction.fromAccountId, "", "picked when the draft is confirmed")
        XCTAssertEqual(draft.transaction.fromAmount, .zero)
        XCTAssertEqual(draft.transaction.categoryId, "cat-1")
        XCTAssertEqual(draft.id, OccurrenceID.make(day: today, type: .expense, amount: nil, accountId: nil, categoryId: "cat-1"))
    }

    func testGenerateFrom_isTheLowerBound() async {
        let rule = RecurringRule.rent(generateFrom: .day(2026, 10, 1))
        deps.rules.rules = [rule]

        let report = await sut.execute()

        XCTAssertEqual(report.draftsCreated, [rule.occurrenceId(on: .day(2026, 10, 16)), rule.occurrenceId(on: today)])
    }

    func testEndDate_ruleEndingTodayStillMakesToday_anEndedRuleMakesNothing() async {
        let endsToday = RecurringRule.rent(id: "a", frequency: .weekly, startDate: .day(2026, 11, 2), endDate: today)
        let ended = RecurringRule.rent(id: "b", accountId: "acc-2", endDate: .day(2026, 11, 15))
        deps.rules.rules = [endsToday, ended]

        let report = await sut.execute()

        XCTAssertEqual(
            report.draftsCreated,
            [.day(2026, 11, 2), .day(2026, 11, 9), today].map(endsToday.occurrenceId(on:)),
            "ended yesterday: listed under Ended, not generated"
        )
    }

    func testCatchUpAfterTwentyMissedMonths_createsTheLatestTwelve() async {
        let rule = RecurringRule.rent(startDate: .day(2025, 3, 16))
        deps.rules.rules = [rule]

        let report = await sut.execute()

        let expectedDays = (0..<12).map { CalendarDay.day(2025, 12, 16).adding(months: $0) }
        XCTAssertEqual(report.draftsCreated, expectedDays.map(rule.occurrenceId(on:)))
    }

    func testSkippedTombstonedConfirmedAndDraftedDays_areNotGeneratedAgain() async {
        let rule = RecurringRule.rent(generateFrom: .day(2026, 8, 1), skippedDates: [.day(2026, 8, 16)])
        deps.rules.rules = [rule]
        deps.store.tombstones = [rule.occurrenceId(on: .day(2026, 9, 16))]
        deps.store.transactions = [occurrence(of: rule, on: .day(2026, 10, 16))]
        deps.drafts.drafts = [TransactionDraft(
            transaction: occurrence(of: rule, on: today),
            spokenText: "",
            recurrence: RecurrenceReference(ruleId: rule.id, occurrenceDay: today)
        )]

        let report = await sut.execute()

        XCTAssertTrue(report.draftsCreated.isEmpty)
        XCTAssertTrue(deps.drafts.savedDrafts.isEmpty)
    }

    func testRunningTwice_createsNothingNew() async {
        deps.rules.rules = [.rent(generateFrom: .day(2026, 10, 1)), .rent(id: "auto", scope: .shared, accountId: "acc-2", generateFrom: .day(2026, 10, 1), addAutomatically: true)]

        await sut.execute()
        let second = await sut.execute()

        XCTAssertEqual(deps.drafts.savedDrafts.count, 2)
        XCTAssertEqual(deps.store.created.count, 2)
        XCTAssertEqual(second, RecurringOccurrencesReport())
    }

    func testTwoConcurrentRuns_createOneDraftEach() async {
        deps.rules.rules = [.rent(generateFrom: .day(2026, 9, 1))]

        async let first = sut.execute()
        async let second = sut.execute()
        let reports = await [first, second]

        XCTAssertEqual(deps.drafts.savedDrafts.count, 3)
        XCTAssertEqual(Set(deps.drafts.savedDrafts.map(\.id)).count, 3)
        XCTAssertEqual(reports.map(\.draftsCreated.count).sorted(), [0, 3])
    }

    func testIdenticalRulesOfTwoMembers_makeOneOccurrence() async {
        deps.rules.rules = [
            .rent(id: "mine", generateFrom: today),
            .rent(id: "theirs", generateFrom: today)
        ]

        await sut.execute()

        XCTAssertEqual(deps.drafts.savedDrafts.count, 1, "same payment, same day, same id")
    }

    func testUnsupportedRule_isSkipped() async {
        deps.rules.rules = [.rent(frequency: RecurrenceFrequency(storedValue: "hourly"), generateFrom: today)]

        let report = await sut.execute()

        XCTAssertEqual(report, RecurringOccurrencesReport())
    }

    func testNoDocument_skipsSharedRules_stillMakesPrivateDrafts_thenCatchesUp() async {
        let privateRule = RecurringRule.rent(id: "p", generateFrom: today)
        let sharedRule = RecurringRule.rent(id: "s", accountId: "acc-2", generateFrom: today, addAutomatically: true)
        deps.rules.rules = [privateRule, sharedRule]
        deps.documentAvailable = false

        let closed = await sut.execute()
        deps.documentAvailable = true
        let open = await sut.execute()

        XCTAssertTrue(closed.skippedSharedRules)
        XCTAssertEqual(closed.draftsCreated, [privateRule.occurrenceId(on: today)])
        XCTAssertTrue(closed.transactionsCreated.isEmpty)
        XCTAssertEqual(open.transactionsCreated, [sharedRule.occurrenceId(on: today)])
        XCTAssertTrue(open.draftsCreated.isEmpty)
        XCTAssertFalse(open.skippedSharedRules)
    }

    func testDocumentClosesDuringTheRun_stopsSharedWritesWithoutFailing() async {
        deps.rules.rules = [.rent(scope: .shared, generateFrom: .day(2026, 10, 1), addAutomatically: true)]
        deps.store.createError = DocumentUnavailableError(availability: .closed)

        let report = await sut.execute()

        XCTAssertTrue(report.skippedSharedRules)
        XCTAssertEqual(report.failedOccurrences, 0)
        XCTAssertTrue(deps.drafts.drafts.isEmpty)
        XCTAssertTrue(deps.recorder.errors.isEmpty, "expected, retried on the next trigger")
    }

    func testSaveFailure_isTrackedAndTheRunGoesOn() async {
        let failing = RecurringRule.rent(id: "auto", scope: .shared, generateFrom: today, addAutomatically: true)
        let other = RecurringRule.rent(id: "draft", accountId: "acc-2", generateFrom: today)
        deps.rules.rules = [failing, other]
        deps.store.createError = NSError(domain: "store", code: 1)

        let report = await sut.execute()

        XCTAssertEqual(report.failedOccurrences, 1)
        XCTAssertEqual(report.draftsCreated, [other.occurrenceId(on: today)])
        XCTAssertEqual(deps.recorder.errors.count, 1)
    }

    func testDeletionCheckFails_createsNothingForThatDay() async {
        deps.rules.rules = [.rent(generateFrom: today)]
        deps.deletedCheckError = NSError(domain: "automerge", code: 1)

        let report = await sut.execute()

        XCTAssertTrue(report.draftsCreated.isEmpty)
        XCTAssertEqual(report.failedOccurrences, 1)
    }

    func testCancelledRun_stopsBeforeCreatingAnything() async {
        deps.rules.rules = [.rent(generateFrom: .day(2026, 9, 1))]

        let task = Task { await sut.execute() }
        task.cancel()
        let report = await task.value

        XCTAssertTrue(report.wasCancelled)
        XCTAssertTrue(deps.drafts.savedDrafts.isEmpty)
    }

    // MARK: - Reconcile

    func testReconcile_deletesDraftsNoLongerDue_keepsTheRest() async {
        let rule = RecurringRule.rent(generateFrom: .day(2026, 12, 1), skippedDates: [.day(2026, 9, 16)])
        let confirmed = recurringDraft(of: rule, on: .day(2026, 8, 16))
        let skipped = recurringDraft(of: rule, on: .day(2026, 9, 16))
        let tombstoned = recurringDraft(of: rule, on: .day(2026, 10, 16))
        let due = recurringDraft(of: rule, on: today)
        let orphan = recurringDraft(of: .rent(id: "gone", accountId: "acc-2"), on: today)
        let siri = TransactionDraft(transaction: Transaction(id: "siri", type: .expense, fromAmount: 5, fromAccountId: "acc-1"), spokenText: "coffee")
        deps.rules.rules = [rule]
        deps.drafts.drafts = [confirmed, skipped, tombstoned, due, orphan, siri]
        deps.store.transactions = [occurrence(of: rule, on: .day(2026, 8, 16))]
        deps.store.tombstones = [tombstoned.id]

        let report = await sut.execute()

        XCTAssertEqual(Set(report.draftsDeleted), [confirmed.id, skipped.id, tombstoned.id, orphan.id])
        XCTAssertEqual(Set(deps.drafts.drafts.map(\.id)), [due.id, "siri"])
    }

    func testReconcile_withoutDocument_keepsTombstonedDrafts() async {
        let rule = RecurringRule.rent(generateFrom: .day(2026, 12, 1))
        let tombstoned = recurringDraft(of: rule, on: .day(2026, 10, 16))
        deps.rules.rules = [rule]
        deps.drafts.drafts = [tombstoned]
        deps.store.tombstones = [tombstoned.id]
        deps.documentAvailable = false

        let report = await sut.execute()

        XCTAssertTrue(report.draftsDeleted.isEmpty, "tombstones are unknown without a document")
    }

    func testReconcile_removesLeftoverPrivateCopiesAndRemindersOfMissingRules() async {
        deps.rules.rules = [.rent(id: "kept", generateFrom: .day(2026, 12, 1))]
        deps.rules.leftoverPrivateCopies = ["kept"]
        deps.reminders.reminders = [
            RecurringReminder(ruleId: "kept", isEnabled: true),
            RecurringReminder(ruleId: "gone", isEnabled: true)
        ]

        await sut.execute()

        XCTAssertTrue(deps.rules.leftoverPrivateCopies.isEmpty)
        XCTAssertEqual(deps.reminders.deletedRuleIds, ["gone"])
    }

    func testReconcile_withoutDocument_keepsReminders() async {
        deps.reminders.reminders = [RecurringReminder(ruleId: "gone", isEnabled: true)]
        deps.documentAvailable = false

        await sut.execute()

        XCTAssertTrue(deps.reminders.deletedRuleIds.isEmpty, "shared rules aren't known without a document")
    }
}

// MARK: - Private Methods

private extension RecurringOccurrencesRunnerTests {
    func dateAtTenUTC(_ day: CalendarDay) -> Date {
        day.startDate(in: deps.clockValue.calendar).addingTimeInterval(10 * 3_600)
    }

    func occurrence(
        of rule: RecurringRule,
        on day: CalendarDay
    ) -> Transaction {
        rule.occurrenceTransaction(on: day, isDraft: false, createdBy: nil, timeZone: deps.clockValue.calendar.timeZone)
    }

    func recurringDraft(
        of rule: RecurringRule,
        on day: CalendarDay
    ) -> TransactionDraft {
        TransactionDraft(
            transaction: occurrence(of: rule, on: day),
            spokenText: "",
            recurrence: RecurrenceReference(ruleId: rule.id, occurrenceDay: day)
        )
    }
}
