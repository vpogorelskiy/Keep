import Analytics
import CoreDomain
import Foundation
import RecurringApi
import XCTest
@testable import Recurring

/// Add, Copy and Edit with Repeat.
@MainActor
final class SaveTransactionWithRepeatUseCaseTests: XCTestCase {
    private var deps: RecurringTestDeps!
    private var sut: SaveTransactionWithRepeatUseCaseImpl!
    private let today = CalendarDay.day(2026, 11, 16)

    override func setUp() async throws {
        try await super.setUp()
        deps = RecurringTestDeps(today: today)
        sut = SaveTransactionWithRepeatUseCaseImpl(deps: deps)
    }

    func testAdd_givesTheTransactionTheOccurrenceIdOfItsDay_andCreatesTheRule() async throws {
        let result = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)

        let rule = try XCTUnwrap(result.repeatOutcome.rule)
        XCTAssertEqual(result.transaction.id, rule.occurrenceId(on: today))
        XCTAssertEqual(deps.store.created.map(\.id), [rule.occurrenceId(on: today)])
        XCTAssertEqual(rule.startDate, today)
        XCTAssertEqual(rule.generateFrom, today)
        XCTAssertEqual(rule.type, .expense)
        XCTAssertEqual(rule.amount, Amount(rawValue: 250_000))
        XCTAssertEqual(rule.accountId, "acc-1")
        XCTAssertEqual(rule.categoryId, "cat-1")
        XCTAssertEqual(rule.description, "Netflix")
        XCTAssertEqual(rule.tags, ["fun"])
        XCTAssertEqual(rule.createdBy, "Anna")
        XCTAssertEqual(rule.scope, .private, "a draft rule stays on this iPhone")
        XCTAssertEqual(deps.rules.rules, [rule])
        XCTAssertEqual(deps.recorder.events, [.entityCreated(.recurringRule)])
    }

    func testAdd_thenGenerator_doesNotMakeTheFirstOccurrenceAgain() async throws {
        _ = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)

        let report = await RecurringOccurrencesRunner(deps: deps).execute()

        XCTAssertTrue(report.draftsCreated.isEmpty)
    }

    func testCopy_isANewTransactionLikeAdd() async throws {
        let original = expense(on: .day(2026, 11, 1))

        let result = try await sut.execute(transaction: original, repeat: monthly(), origin: .copy)

        let rule = try XCTUnwrap(result.repeatOutcome.rule)
        XCTAssertNotEqual(result.transaction.id, original.id)
        XCTAssertEqual(result.transaction.id, rule.occurrenceId(on: .day(2026, 11, 1)))
        XCTAssertEqual(rule.generateFrom, today, "an older date isn't backfilled")
    }

    func testEdit_keepsTheId_andStartsGeneratingAfterTheTransactionsDay() async throws {
        let edited = expense(on: today)

        let result = try await sut.execute(transaction: edited, repeat: monthly(), origin: .edit)

        let rule = try XCTUnwrap(result.repeatOutcome.rule)
        XCTAssertEqual(result.transaction.id, "t1")
        XCTAssertEqual(deps.store.updated.map(\.id), ["t1"])
        XCTAssertTrue(deps.store.created.isEmpty)
        XCTAssertEqual(rule.startDate, today)
        XCTAssertEqual(rule.generateFrom, today.adding(days: 1))
    }

    func testEditOfAnOldTransaction_startsGeneratingToday_withoutCatchUpDrafts() async throws {
        let edited = expense(on: .day(2025, 6, 10))

        let result = try await sut.execute(transaction: edited, repeat: RepeatSettings(frequency: .daily), origin: .edit)
        let report = await RecurringOccurrencesRunner(deps: deps).execute()

        let rule = try XCTUnwrap(result.repeatOutcome.rule)
        XCTAssertEqual(rule.startDate, .day(2025, 6, 10))
        XCTAssertEqual(rule.generateFrom, today, "never before today: no backfill")
        XCTAssertEqual(report.draftsCreated, [rule.occurrenceId(on: today)])
    }

    func testIncome_takesTheReceivingSide() async throws {
        let income = Transaction(
            id: "t2",
            type: .income,
            fromAmount: .zero,
            toAmount: 1_000,
            fromAccountId: "",
            toAccountId: "acc-2",
            categoryId: "cat-salary",
            date: noon(today)
        )

        let result = try await sut.execute(transaction: income, repeat: monthly(), origin: .add)

        XCTAssertEqual(result.repeatOutcome.rule?.type, .income)
        XCTAssertEqual(result.repeatOutcome.rule?.amount, 1_000)
        XCTAssertEqual(result.repeatOutcome.rule?.accountId, "acc-2")
    }

    func testTransferOrSplit_savesWithoutARule() async throws {
        let transfer = Transaction(id: "t3", type: .transfer, fromAmount: 5, toAmount: 5, fromAccountId: "acc-1", toAccountId: "acc-2")
        var split = expense(on: today)
        split.groupId = "group-1"

        let transferResult = try await sut.execute(transaction: transfer, repeat: monthly(), origin: .add)
        let splitResult = try await sut.execute(transaction: split, repeat: monthly(), origin: .edit)

        XCTAssertNil(transferResult.repeatOutcome.rule)
        XCTAssertNil(splitResult.repeatOutcome.rule)
        XCTAssertEqual(transferResult.transaction.id, "t3")
        XCTAssertEqual(deps.store.created.map(\.id), ["t3"])
        XCTAssertEqual(deps.store.updated.map(\.id), ["t1"])
        XCTAssertTrue(deps.rules.rules.isEmpty)
    }

    func testKeepAmountOff_savesAnyAmount_butAutomaticForcesTheAmount() async throws {
        var anyAmount = monthly()
        anyAmount.keepsAmount = false
        var automatic = anyAmount
        automatic.addAutomatically = true

        let draftRule = try await sut.execute(transaction: expense(on: today), repeat: anyAmount, origin: .add)
        let automaticRule = try await sut.execute(transaction: expense(on: .day(2026, 11, 15)), repeat: automatic, origin: .add)

        XCTAssertNil(draftRule.repeatOutcome.rule?.amount)
        XCTAssertEqual(draftRule.repeatOutcome.rule?.accountId, "acc-1")
        XCTAssertEqual(automaticRule.repeatOutcome.rule?.amount, Amount(rawValue: 250_000))
        XCTAssertEqual(automaticRule.repeatOutcome.rule?.scope, .shared)
    }

    func testKeepAccountOff_savesAnyAccountAndAnyAmount_evenWithAmountOn() async throws {
        var anyAccount = monthly()
        anyAccount.keepsAccount = false
        anyAccount.keepsAmount = true

        let result = try await sut.execute(transaction: expense(on: today), repeat: anyAccount, origin: .add)

        let rule = try XCTUnwrap(result.repeatOutcome.rule)
        XCTAssertNil(rule.accountId)
        XCTAssertNil(rule.amount, "an amount needs an account")
        XCTAssertEqual(rule.categoryId, "cat-1")
        XCTAssertEqual(rule.scope, .private)
        XCTAssertEqual(result.transaction.id, rule.occurrenceId(on: today))
        XCTAssertEqual(result.transaction.fromAccountId, "acc-1", "the transaction itself keeps its account")
        XCTAssertEqual(deps.rules.rules, [rule])
    }

    func testAutomatic_ignoresTheAccountAndAmountSwitches() async throws {
        var automatic = monthly()
        automatic.addAutomatically = true
        automatic.keepsAccount = false
        automatic.keepsAmount = false

        let result = try await sut.execute(transaction: expense(on: today), repeat: automatic, origin: .add)

        let rule = try XCTUnwrap(result.repeatOutcome.rule)
        XCTAssertEqual(rule.accountId, "acc-1")
        XCTAssertEqual(rule.amount, Amount(rawValue: 250_000))
        XCTAssertEqual(rule.tags, ["fun"])
    }

    func testKeepTagsOff_savesNoTags_draftOrAutomatic() async throws {
        var draft = monthly()
        draft.keepsTags = false
        var automatic = draft
        automatic.addAutomatically = true

        let draftResult = try await sut.execute(transaction: expense(on: today), repeat: draft, origin: .add)
        let automaticResult = try await sut.execute(transaction: expense(on: .day(2026, 11, 15)), repeat: automatic, origin: .add)

        XCTAssertEqual(draftResult.repeatOutcome.rule?.tags, [])
        XCTAssertEqual(automaticResult.repeatOutcome.rule?.tags, [])
        XCTAssertEqual(draftResult.transaction.tags, ["fun"], "the transaction keeps its tags")
    }

    func testTransactionWithoutCategory_savesTheTransaction_reportsTheRuleFailed() async throws {
        var uncategorized = expense(on: today)
        uncategorized.categoryId = nil

        let result = try await sut.execute(transaction: uncategorized, repeat: monthly(), origin: .add)

        guard case .ruleFailed(let error) = result.repeatOutcome else {
            return XCTFail("expected the rule to fail, got \(result.repeatOutcome)")
        }
        XCTAssertEqual(error as? RecurringRuleValidationError, .missingCategory)
        XCTAssertEqual(deps.store.created.count, 1)
        XCTAssertTrue(deps.rules.rules.isEmpty)
    }

    func testScope_followsCreateAs() async throws {
        var automatic = monthly()
        automatic.addAutomatically = true

        let draftRule = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)
        let automaticRule = try await sut.execute(transaction: expense(on: .day(2026, 11, 15)), repeat: automatic, origin: .add)

        XCTAssertEqual(draftRule.repeatOutcome.rule?.scope, .private, "Draft: this iPhone only")
        XCTAssertEqual(automaticRule.repeatOutcome.rule?.scope, .shared, "Transaction: the space")
    }

    func testReminder_isSavedForTheRule() async throws {
        var settings = monthly()
        settings.remindsOnDueDay = true
        settings.reminderTimeOfDayMinutes = 8 * 60

        let result = try await sut.execute(transaction: expense(on: today), repeat: settings, origin: .add)

        let ruleId = try XCTUnwrap(result.repeatOutcome.rule?.id)
        XCTAssertEqual(deps.reminders.reminders, [RecurringReminder(ruleId: ruleId, isEnabled: true, timeOfDayMinutes: 480)])
    }

    func testRuleSaveFails_transactionStays_failureReportedAndTracked() async throws {
        deps.rules.saveError = NSError(domain: "store", code: 1)

        let result = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)

        guard case .ruleFailed = result.repeatOutcome else {
            return XCTFail("expected the rule failure, got \(result.repeatOutcome)")
        }
        XCTAssertEqual(deps.store.created.count, 1)
        XCTAssertEqual(deps.recorder.eventNames, ["error_occurred"])
        XCTAssertEqual(deps.recorder.errors.count, 1)
    }

    func testReminderSaveFails_ruleStays_failureReported() async throws {
        deps.reminders.saveError = NSError(domain: "store", code: 1)
        var settings = monthly()
        settings.remindsOnDueDay = true

        let result = try await sut.execute(transaction: expense(on: today), repeat: settings, origin: .add)

        guard case .reminderFailed(let rule, _) = result.repeatOutcome else {
            return XCTFail("expected the reminder failure, got \(result.repeatOutcome)")
        }
        XCTAssertEqual(deps.rules.rules, [rule])
    }

    func testTransactionSaveFails_throws_andSavesNoRule() async {
        deps.store.createError = NSError(domain: "store", code: 1)

        do {
            _ = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)
            XCTFail("expected the save to fail")
        } catch {}

        XCTAssertTrue(deps.rules.rules.isEmpty)
    }

    func testAdd_identicalPaymentAlreadySavedThatDay_updatesIt() async throws {
        let first = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)

        let second = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)

        XCTAssertEqual(second.transaction.id, first.transaction.id)
        XCTAssertEqual(deps.store.created.count, 1)
        XCTAssertEqual(deps.store.updated.map(\.id), [first.transaction.id])
    }

    func testAdd_occurrenceIdDeletedBefore_savesUnderANewId_andSkipsTheDay() async throws {
        let deletedId = occurrenceId(on: today)
        deps.store.tombstones = [deletedId]

        let result = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)

        let rule = try XCTUnwrap(result.repeatOutcome.rule)
        XCTAssertEqual(rule.occurrenceId(on: today), deletedId, "the setup must hit the rule's own id")
        XCTAssertNotEqual(result.transaction.id, deletedId)
        XCTAssertNotEqual(result.transaction.id, "t1", "a fresh id, not the form's")
        XCTAssertEqual(deps.store.created.map(\.id), [result.transaction.id])
        XCTAssertEqual(rule.skippedDates, [today])
        XCTAssertEqual(deps.rules.rules.first?.skippedDates, [today])
        let report = await RecurringOccurrencesRunner(deps: deps).execute()
        XCTAssertTrue(report.draftsCreated.isEmpty, "the day isn't drafted again")
    }

    func testCopy_occurrenceIdDeletedBefore_savesUnderANewId() async throws {
        let day = CalendarDay.day(2026, 11, 1)
        let deletedId = occurrenceId(on: day)
        deps.store.tombstones = [deletedId]

        let result = try await sut.execute(transaction: expense(on: day), repeat: monthly(), origin: .copy)

        XCTAssertNotEqual(result.transaction.id, deletedId)
        XCTAssertEqual(result.repeatOutcome.rule?.skippedDates, [day])
    }

    func testEdit_doesNotAskAboutTombstones_andKeepsItsId() async throws {
        deps.deletedCheckError = NSError(domain: "document", code: 1)

        let result = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .edit)

        XCTAssertEqual(result.transaction.id, "t1")
        XCTAssertEqual(result.repeatOutcome.rule?.skippedDates, [])
    }

    func testAdd_tombstoneCheckFails_throws_andSavesNothing() async {
        deps.deletedCheckError = NSError(domain: "document", code: 1)

        do {
            _ = try await sut.execute(transaction: expense(on: today), repeat: monthly(), origin: .add)
            XCTFail("expected the check to fail")
        } catch {
            XCTAssertEqual((error as NSError).domain, "document")
        }

        XCTAssertTrue(deps.store.created.isEmpty)
        XCTAssertTrue(deps.rules.rules.isEmpty)
    }
}

// MARK: - Private Methods

private extension SaveTransactionWithRepeatUseCaseTests {
    /// The occurrence id of `expense(on:)`'s payment on `day`.
    func occurrenceId(on day: CalendarDay) -> String {
        OccurrenceID.make(day: day, type: .expense, amount: Amount(rawValue: 250_000), accountId: "acc-1", categoryId: "cat-1")
    }

    func monthly() -> RepeatSettings {
        RepeatSettings(frequency: .monthly)
    }

    func noon(_ day: CalendarDay) -> Date {
        day.startDate(in: deps.clockValue.calendar).addingTimeInterval(12 * 3_600)
    }

    func expense(on day: CalendarDay) -> Transaction {
        Transaction(
            id: "t1",
            type: .expense,
            fromAmount: Amount(rawValue: 250_000),
            fromAccountId: "acc-1",
            categoryId: "cat-1",
            description: "Netflix",
            date: noon(day),
            tags: ["fun"]
        )
    }
}
