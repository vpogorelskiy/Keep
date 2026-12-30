import Assets
import CoreDomain
import CoreUI
import RecurringApi
import TestSupport
import XCTest
@testable import Recurring

/// Settings › Manage › Recurring.
@MainActor
final class RecurringRulesViewModelTests: XCTestCase {
    // MARK: - Sections and rows

    func testRows_ActiveInListOrderThenEnded_WithSubtitles() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        let rent = makeRule(id: "rent", name: "Rent", amount: 900)
        let gym = makeRule(id: "gym", name: "Gym", frequency: .weekly, scope: .shared, addAutomatically: true)
        let netflix = makeRule(id: "netflix", name: "Netflix", endDate: RecurringUITestClock.day(2026, 10, 31))
        deps.observe.subject.send(RecurringRuleList(
            active: [
                RecurringRuleListItem(rule: rent, status: .active, nextOccurrence: RecurringUITestClock.day(2026, 11, 18)),
                RecurringRuleListItem(rule: gym, status: .active, nextOccurrence: RecurringUITestClock.day(2026, 11, 20))
            ],
            ended: [RecurringRuleListItem(rule: netflix, status: .ended, nextOccurrence: nil)]
        ))

        observe(sut)
        await waitUntil { sut.activeRows.count == 2 && sut.endedRows.count == 1 }

        XCTAssertEqual(sut.activeRows.map(\.id), ["rent", "gym"])
        XCTAssertEqual(sut.activeRows[0].subtitle, "Monthly · Next 18 Nov")
        XCTAssertEqual(sut.activeRows[1].subtitle, "Weekly · Next 20 Nov · Automatic")
        XCTAssertEqual(sut.endedRows[0].subtitle, "Monthly · Ended 31 Oct")
        XCTAssertTrue(sut.endedRows[0].isEnded)
        XCTAssertFalse(sut.activeRows[0].isEnded)
        XCTAssertEqual(sut.activeRows[0].kind, .expense)
        XCTAssertTrue(sut.activeRows[0].amountText?.contains("900") ?? false, "formatted in the account's currency")
        XCTAssertTrue(sut.activeRows[0].amountText?.contains("€") ?? false)
        XCTAssertFalse(sut.isEmpty)
    }

    func testRow_NextDateInAnotherYear_ShowsTheYear() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        let rule = makeRule(id: "tax", name: "Tax", frequency: .yearly)
        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: rule, status: .active, nextOccurrence: RecurringUITestClock.day(2027, 4, 30))],
            ended: []
        ))

        observe(sut)
        await waitUntil { sut.activeRows.count == 1 }

        XCTAssertEqual(sut.activeRows[0].subtitle, "Yearly · Next 30 Apr 2027")
    }

    func testRow_AnyAmountAndNoName_UsesCategoryNameAndNoAmount() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        let rule = makeRule(id: "food", name: "  ", amount: nil)
        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: rule, status: .active, nextOccurrence: RecurringUITestClock.day(2026, 11, 18))],
            ended: []
        ))

        observe(sut)
        await waitUntil { sut.activeRows.count == 1 }

        XCTAssertEqual(sut.activeRows[0].title, "Housing", "the category's name")
        XCTAssertNil(sut.activeRows[0].amountText, "Any amount")
        XCTAssertFalse(sut.activeRows[0].isAmountHidden)
        XCTAssertEqual(sut.activeRows[0].iconId, "house", "the category's catalogue icon")
    }

    func testRow_AccountGone_HidesTheAmount() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        var rule = makeRule(id: "rent", name: "Rent", amount: 900)
        rule.accountId = "deleted-account"
        let anyAmount = makeRule(id: "food", name: "Food", amount: nil)
        deps.observe.subject.send(RecurringRuleList(
            active: [
                RecurringRuleListItem(rule: rule, status: .active, nextOccurrence: RecurringUITestClock.day(2026, 11, 18)),
                RecurringRuleListItem(rule: anyAmount, status: .active, nextOccurrence: RecurringUITestClock.day(2026, 11, 19))
            ],
            ended: []
        ))

        observe(sut)
        await waitUntil { sut.activeRows.count == 2 }

        XCTAssertNil(sut.activeRows[0].amountText, "no bare number without a currency")
        XCTAssertTrue(sut.activeRows[0].isAmountHidden, "not shown as Any amount either")
        XCTAssertNil(sut.activeRows[1].amountText)
        XCTAssertFalse(sut.activeRows[1].isAmountHidden, "Any amount is still shown")
    }

    func testRow_UnsupportedRule_HasNoDateAndCantBeOpened() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        var rule = makeRule(id: "future", name: "Future")
        rule.frequency = RecurrenceFrequency(storedValue: "fortnightly")
        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: rule, status: .unsupported, nextOccurrence: nil)],
            ended: []
        ))

        observe(sut)
        await waitUntil { sut.activeRows.count == 1 }

        XCTAssertFalse(sut.activeRows[0].isEditable)
        XCTAssertNil(sut.activeRows[0].subtitle, "no frequency this version knows, no next date")
        XCTAssertEqual(sut.activeRows[0].title, "Future")
    }

    func testEmptyList_IsEmptyOnceLoaded() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        XCTAssertFalse(sut.isEmpty, "not before the rules were read")

        observe(sut)
        await waitUntil { sut.hasLoaded }

        XCTAssertTrue(sut.isEmpty)
    }

    func testRulesChange_ListFollows() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        observe(sut)
        await waitUntil { sut.hasLoaded }

        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: makeRule(id: "rent", name: "Rent"), status: .active, nextOccurrence: nil)],
            ended: []
        ))

        await waitUntil { sut.activeRows.map(\.id) == ["rent"] }
        XCTAssertFalse(sut.isEmpty)
    }

    // MARK: - Delete

    func testDelete_AsksThenDeletes() async throws {
        let deps = makeDeps()
        let sut = makeSut(deps)
        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: makeRule(id: "rent", name: "Rent"), status: .active, nextOccurrence: nil)],
            ended: []
        ))
        observe(sut)
        await waitUntil { sut.activeRows.count == 1 }
        let row = try XCTUnwrap(sut.activeRows.first)

        sut.requestDelete(row)
        XCTAssertEqual(sut.pendingDeletion?.id, "rent")
        XCTAssertTrue(deps.delete.deletedIds.isEmpty, "nothing deleted before the confirmation")
        // The alert clears its binding as it closes, before the Delete action runs.
        sut.pendingDeletion = nil

        await sut.confirmDelete(row)

        XCTAssertEqual(deps.delete.deletedIds, ["rent"])
        XCTAssertNil(sut.pendingDeletion)
        XCTAssertNil(sut.toast)
    }

    func testDeleteFailure_IsLoggedTrackedAndShownAsAToast() async throws {
        let deps = makeDeps()
        deps.delete.error = MockRepeatError.failed
        let sut = makeSut(deps)
        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: makeRule(id: "rent", name: "Rent"), status: .active, nextOccurrence: nil)],
            ended: []
        ))
        observe(sut)
        await waitUntil { sut.activeRows.count == 1 }

        let row = try XCTUnwrap(sut.activeRows.first)
        sut.requestDelete(row)
        await sut.confirmDelete(row)

        XCTAssertEqual(deps.recorder.errors.count, 1)
        XCTAssertNil(sut.pendingDeletion)
        XCTAssertEqual(sut.toast?.message, Strings.Recurring.deleteFailed)
        XCTAssertEqual(sut.activeRows.map(\.id), ["rent"], "the rule stays in the list")
    }

    // MARK: - Messages from Edit Recurring

    func testEditRecurringCouldNotOpen_ShowsItsToastOnTheList() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        observe(sut)
        await waitUntil { sut.hasLoaded }

        deps.feedbackChannel.post(Strings.Recurring.openFailed)

        await waitUntil { sut.toast?.message == Strings.Recurring.openFailed }
    }

    /// Edit Recurring covers the list, so the list isn't reading when the message is posted.
    func testMessagePostedWhileTheListIsCovered_IsShownOnReturn_Once() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        let firstAppearance = observe(sut)
        await waitUntil { sut.hasLoaded }
        firstAppearance.cancel()
        await firstAppearance.value

        deps.feedbackChannel.post(Strings.Recurring.openFailed)
        let secondAppearance = observe(sut)
        await waitUntil { sut.toast?.message == Strings.Recurring.openFailed }

        sut.toast = nil
        secondAppearance.cancel()
        await secondAppearance.value
        XCTAssertNil(deps.feedbackChannel.takeMessage(), "taken, so it isn't shown again")
    }

    // MARK: - Covered by Edit Recurring

    func testChangesWhileCovered_AreShownOnReturn() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        let firstAppearance = observe(sut)
        await waitUntil { sut.hasLoaded }
        firstAppearance.cancel()
        await firstAppearance.value
        XCTAssertEqual(deps.observe.subject.readerCount, 0)

        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: makeRule(id: "rent", name: "Rent"), status: .active, nextOccurrence: nil)],
            ended: []
        ))
        XCTAssertTrue(sut.activeRows.isEmpty)

        observe(sut)
        await waitUntil { sut.activeRows.map(\.id) == ["rent"] }
    }

    func testAccountChange_RebuildsTheRows() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        deps.observe.subject.send(RecurringRuleList(
            active: [RecurringRuleListItem(rule: makeRule(id: "rent", name: "Rent"), status: .active, nextOccurrence: nil)],
            ended: []
        ))
        observe(sut)
        await waitUntil { sut.activeRows.count == 1 }

        deps.accounts.send([])

        await waitUntil { sut.activeRows.first?.isAmountHidden == true }
    }
}

// MARK: - Private Methods

private extension RecurringRulesViewModelTests {
    /// Runs the screen's `.task` until the test ends or the returned task is cancelled.
    @discardableResult
    func observe(_ sut: RecurringRulesViewModel) -> Task<Void, Never> {
        let task = Task { await sut.observe() }
        addTeardownBlock { task.cancel() }
        return task
    }

    func makeDeps() -> TestRecurringRulesDeps {
        let deps = TestRecurringRulesDeps()
        deps.accounts.send([Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "EUR")])
        deps.categories.send([SpendingCategory(id: "cat-1", name: "Housing", icon: "house")])
        return deps
    }

    func makeSut(_ deps: TestRecurringRulesDeps) -> RecurringRulesViewModel {
        RecurringRulesViewModel(
            deps: deps,
            calendar: RecurringUITestClock.calendar,
            locale: RecurringUITestClock.locale,
            now: { RecurringUITestClock.now }
        )
    }

    func makeRule(
        id: String,
        name: String,
        amount: Amount? = 900,
        frequency: RecurrenceFrequency = .monthly,
        scope: RecurringRule.Scope = .private,
        addAutomatically: Bool = false,
        endDate: CalendarDay? = nil
    ) -> RecurringRule {
        RecurringRule(
            id: id,
            scope: scope,
            type: .expense,
            amount: amount,
            accountId: "acc-1",
            categoryId: "cat-1",
            description: name,
            frequency: frequency,
            startDate: RecurringUITestClock.day(2026, 1, 18),
            endDate: endDate,
            addAutomatically: addAutomatically
        )
    }
}
