import AccountsApi
import Assets
import CoreDomain
import CoreUI
import Icons
import Observation
import RecurringApi
import TestSupport
import XCTest
@testable import Recurring

/// New / Edit Recurring.
@MainActor
final class RecurringRuleFormViewModelTests: XCTestCase {
    // MARK: - New rule

    func testNewRule_StartsWithThePreferredAccountMonthlyFromToday() async {
        let deps = makeDeps()
        deps.preferredAccount = "acc-2"
        let sut = makeSut(deps)

        await sut.load()
        await waitUntil { sut.accountId == "acc-2" }

        XCTAssertEqual(sut.type, .expense)
        XCTAssertNil(sut.amount)
        XCTAssertEqual(sut.title, Strings.Recurring.formNewTitle)
        XCTAssertFalse(sut.isEditing)
        XCTAssertEqual(sut.repeatSettings.frequency, .repeats(.monthly))
        XCTAssertFalse(sut.repeatSettings.frequencyOptions.contains(.never), "a rule always repeats")
        XCTAssertFalse(sut.repeatSettings.showsKeepSection, "the form edits the values directly")
        XCTAssertEqual(CalendarDay(sut.repeatSettings.startDate, in: RecurringUITestClock.calendar), RecurringUITestClock.day(2026, 11, 17))
    }

    func testNewRule_WithoutPreferredAccount_TakesTheFirst() async {
        let deps = makeDeps()
        let sut = makeSut(deps)

        await sut.load()

        await waitUntil { sut.accountId == "acc-1" }
    }

    func testValidation_NeedsACategory_AnyAmountIsFineForDrafts() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        await sut.load()
        await waitUntil { sut.accountId == "acc-1" }
        XCTAssertFalse(sut.isValid, "no category yet")
        XCTAssertEqual(sut.namePlaceholder, Strings.Recurring.formNamePlaceholder, "not the row's own label")
        XCTAssertEqual(sut.namePlaceholder, "Optional")

        sut.setCategory(categoryId: "cat-food")

        await waitUntil { sut.isValid }
        XCTAssertEqual(sut.amountText, Strings.Common.anyAmount)
        XCTAssertEqual(sut.namePlaceholder, "Food", "the category's name")
    }

    func testTypes_ExpenseAndIncomeOnly_SwitchingClearsACategoryOfTheOtherType() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        await sut.load()
        sut.setCategory(categoryId: "cat-food")
        await waitUntil { sut.categoryName == "Food" }

        sut.setType(.transfer)
        XCTAssertEqual(sut.type, .expense, "rules have no transfers")

        sut.setType(.income)
        XCTAssertEqual(sut.type, .income)
        XCTAssertEqual(sut.categoryType, .income)
        XCTAssertNil(sut.categoryId, "an expense category doesn't fit an income rule")
    }

    func testAccountAndCategoryRows_ShowTheirCatalogueIcons_NoneUntilChosen() async {
        let deps = makeDeps()
        deps.accounts.send([
            Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "EUR"),
            Account(id: "acc-2", name: "Bank", type: .bankAccount, currencyCode: "EUR", icon: "bank-cards")
        ])
        deps.categories.send([
            SpendingCategory(id: "cat-food", name: "Food", icon: "salad", type: .expense),
            SpendingCategory(id: "cat-other", name: "Other", type: .expense)
        ])
        let sut = makeSut(deps)
        await sut.load()
        await waitUntil { sut.accountId == "acc-1" }

        XCTAssertEqual(sut.accountIconId, AccountType.cash.iconId, "an account without an icon shows its type's")
        XCTAssertNil(sut.categoryIconId, "no category chosen yet")

        sut.setAccount(accountId: "acc-2")
        sut.setCategory(categoryId: "cat-food")
        XCTAssertEqual(sut.accountIconId, "bank-cards")
        XCTAssertEqual(sut.categoryIconId, "salad")

        sut.setCategory(categoryId: "cat-other")
        XCTAssertEqual(sut.categoryIconId, CatalogIconID.category, "a category without an icon shows the default")
    }

    // MARK: - Amount

    func testCreateAsTransaction_RequiresAnAmount() async throws {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)

        sut.repeatSettings.setCreateAs(.transaction)

        XCTAssertFalse(sut.isValid, "an automatic transaction needs its amount")
        XCTAssertNil(sut.amountText, "no Any amount for Create as Transaction")
        sut.openAmountSheet()
        XCTAssertEqual(sut.amountSheetState?.isConfirmEnabled, false, "an empty amount can't be confirmed")

        sut.pressAmountKey(.digit(1))
        sut.pressAmountKey(.digit(2))
        XCTAssertEqual(sut.amountSheetState?.amountValue, "12")
        XCTAssertEqual(sut.amountSheetState?.isConfirmEnabled, true)
        sut.confirmAmount()

        XCTAssertEqual(sut.amount, Amount(12))
        XCTAssertNil(sut.amountSheetState, "Done closes the sheet")
        XCTAssertTrue(sut.isValid)
        XCTAssertTrue(sut.amountText?.contains("12") ?? false)
    }

    /// The form reads Create as from the cards' own view model.
    func testCreateAsInTheCards_InvalidatesTheForm() async {
        let sut = await makeValidNewRule(makeDeps())
        let invalidated = expectation(description: "a view reading isValid is invalidated")
        withObservationTracking { _ = sut.isValid } onChange: { invalidated.fulfill() }

        sut.repeatSettings.setCreateAs(.transaction)

        await fulfillment(of: [invalidated], timeout: 1)
        XCTAssertFalse(sut.isValid, "an automatic transaction needs its amount")
    }

    func testAmountSheet_EmptyDoneForADraftRule_IsAnyAmount() async {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.openAmountSheet()
        sut.pressAmountKey(.digit(5))
        sut.confirmAmount()
        XCTAssertEqual(sut.amount, Amount(5))

        sut.openAmountSheet()
        XCTAssertEqual(sut.amountSheetState?.amountValue, "5", "opens with the current amount")
        sut.pressAmountKey(.delete)
        XCTAssertEqual(sut.amountSheetState?.isConfirmEnabled, true)
        sut.confirmAmount()

        XCTAssertNil(sut.amount)
        XCTAssertEqual(sut.amountText, Strings.Common.anyAmount)
    }

    func testAmountSheet_CloseKeepsTheAmount() async {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.openAmountSheet()
        sut.pressAmountKey(.digit(7))

        sut.closeAmountSheet()

        XCTAssertNil(sut.amount)
        XCTAssertNil(sut.amountSheetState)
    }

    // MARK: - Any account

    func testDraftRule_AccountRowHasAClearButton_TransactionRuleDoesNot() async {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)

        XCTAssertTrue(sut.showsClearAccountButton)
        XCTAssertNil(sut.accountFootnote)
        XCTAssertTrue(sut.isAmountEnabled)

        sut.repeatSettings.setCreateAs(.transaction)

        XCTAssertFalse(sut.showsClearAccountButton, "an automatic transaction needs its account")
        sut.clearAccount()
        XCTAssertEqual(sut.accountId, "acc-1", "ignored for Create as Transaction")
    }

    func testClearAccount_IsAnyAccount_ClearsTheAmount_DisablesAmount() async {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.openAmountSheet()
        sut.pressAmountKey(.digit(5))
        sut.confirmAmount()
        XCTAssertEqual(sut.amount, Amount(5))

        sut.clearAccount()

        XCTAssertNil(sut.accountId)
        XCTAssertNil(sut.amount, "an amount needs an account")
        XCTAssertEqual(sut.accountName, Strings.Recurring.formAnyAccount)
        XCTAssertEqual(sut.accountName, "Any account")
        XCTAssertNil(sut.accountIconId)
        XCTAssertFalse(sut.showsClearAccountButton, "the chevron is back")
        XCTAssertEqual(sut.amountText, Strings.Common.anyAmount)
        XCTAssertFalse(sut.isAmountEnabled)
        XCTAssertEqual(sut.accountFootnote, "Choose an account to enter an amount.")
        XCTAssertTrue(sut.isValid, "a draft rule may have Any account")
        sut.openAmountSheet()
        XCTAssertNil(sut.amountSheetState, "no amount without an account")
    }

    func testAnyAccount_SwitchedToTransaction_IsInvalidUntilAccountAndAmount() async {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.clearAccount()

        sut.repeatSettings.setCreateAs(.transaction)

        XCTAssertFalse(sut.isValid)
        XCTAssertNil(sut.accountName, "no Any account for Create as Transaction")
        XCTAssertNil(sut.amountText)
        sut.setAccount(accountId: "acc-1")
        XCTAssertFalse(sut.isValid, "still no amount")
        sut.openAmountSheet()
        sut.pressAmountKey(.digit(9))
        sut.confirmAmount()
        XCTAssertTrue(sut.isValid)
    }

    func testClearedAccount_StaysClearedWhenTheAccountsChange() async {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.clearAccount()

        deps.accounts.send([Account(id: "acc-3", name: "New", type: .cash, currencyCode: "EUR")])
        // The form receives accounts on the main queue: a block queued after the send runs after it.
        await withCheckedContinuation { continuation in DispatchQueue.main.async { continuation.resume() } }

        XCTAssertNil(sut.accountId)
        XCTAssertEqual(sut.accountName, Strings.Recurring.formAnyAccount)
    }

    func testSave_AnyAccountDraftRule_SavesWithoutAccountAndAmount() async throws {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.clearAccount()

        await sut.save()

        let saved = try XCTUnwrap(deps.save.savedRules.first)
        XCTAssertNil(saved.accountId)
        XCTAssertNil(saved.amount)
        XCTAssertEqual(saved.categoryId, "cat-food")
        XCTAssertEqual(saved.scope, .private)
    }

    func testValidation_CategoryIsRequired_EvenWithAnyAccount() async {
        let deps = makeDeps()
        let sut = makeSut(deps)
        await sut.load()
        await waitUntil { sut.accountId == "acc-1" }
        sut.clearAccount()

        XCTAssertFalse(sut.isValid, "no category")
    }

    // MARK: - Save

    func testSave_SavesTheRuleThenRunsTheGenerator_NoTransaction() async throws {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.name = "  Groceries "
        sut.setTags(["home"])
        sut.repeatSettings.setFrequency(.repeats(.weekly))
        sut.repeatSettings.setInterval(2)

        await sut.save()

        let saved = try XCTUnwrap(deps.save.savedRules.first)
        XCTAssertEqual(saved.description, "Groceries")
        XCTAssertEqual(saved.type, .expense)
        XCTAssertNil(saved.amount, "Any amount")
        XCTAssertEqual(saved.accountId, "acc-1")
        XCTAssertEqual(saved.categoryId, "cat-food")
        XCTAssertEqual(saved.tags, ["home"])
        XCTAssertEqual(saved.frequency, .weekly)
        XCTAssertEqual(saved.interval, 2)
        XCTAssertEqual(saved.startDate, RecurringUITestClock.day(2026, 11, 17))
        XCTAssertEqual(saved.scope, .private, "a draft rule starts private")
        XCTAssertFalse(saved.addAutomatically)
        XCTAssertTrue(deps.saveReminder.savedReminders.isEmpty, "Remind me is off and nothing was stored")
        await waitUntil { deps.runner.runNowCount == 1 }
        XCTAssertTrue(sut.didFinish)
    }

    func testSave_StartsChange_IsSaved() async throws {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        let start = RecurringUITestClock.day(2026, 12, 1).startDate(in: RecurringUITestClock.calendar)

        sut.repeatSettings.setStartDate(start)
        await sut.save()

        XCTAssertEqual(deps.save.savedRules.first?.startDate, RecurringUITestClock.day(2026, 12, 1))
    }

    func testSave_AutomaticRuleIsShared() async throws {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        sut.repeatSettings.setCreateAs(.transaction)
        sut.openAmountSheet()
        sut.pressAmountKey(.digit(9))
        sut.confirmAmount()

        await sut.save()

        let saved = try XCTUnwrap(deps.save.savedRules.first)
        XCTAssertTrue(saved.addAutomatically)
        XCTAssertEqual(saved.scope, .shared)
        XCTAssertEqual(saved.amount, Amount(9))
    }

    func testSave_WithReminder_SavesThisDevicesReminder() async throws {
        let deps = makeDeps()
        let sut = await makeValidNewRule(deps)
        await sut.repeatSettings.setRemindsOnDueDay(true)

        await sut.save()

        let saved = try XCTUnwrap(deps.save.savedRules.first)
        XCTAssertEqual(deps.saveReminder.savedReminders, [
            RecurringReminder(ruleId: saved.id, isEnabled: true, timeOfDayMinutes: RecurringReminder.defaultTimeOfDayMinutes)
        ])
        XCTAssertTrue(sut.didFinish)
    }

    func testSave_ReminderFails_RuleIsSaved_ToastAndTheFormStaysOpen() async {
        let deps = makeDeps()
        deps.saveReminder.error = MockRepeatError.failed
        let sut = await makeValidNewRule(deps)
        await sut.repeatSettings.setRemindsOnDueDay(true)

        await sut.save()

        XCTAssertEqual(deps.save.savedRules.count, 1)
        XCTAssertEqual(deps.recorder.errors.count, 1)
        XCTAssertEqual(sut.failureMessage, Strings.Common.repeatReminderSaveFailed)
        XCTAssertFalse(sut.didFinish, "the form stays open to retry the reminder")
        XCTAssertFalse(sut.isSaving)
        await waitUntil { deps.runner.runNowCount == 1 }
    }

    func testSave_ReminderFailedThenSaveAgain_UpdatesTheSameRuleAndRetriesTheReminder() async throws {
        let deps = makeDeps()
        deps.saveReminder.error = MockRepeatError.failed
        let sut = await makeValidNewRule(deps)
        await sut.repeatSettings.setRemindsOnDueDay(true)
        await sut.save()
        let first = try XCTUnwrap(deps.save.savedRules.first)
        sut.failureMessage = nil

        deps.saveReminder.error = nil
        await sut.save()

        XCTAssertEqual(deps.save.savedRules.map(\.id), [first.id, first.id], "the saved rule again, not a new one")
        XCTAssertEqual(deps.save.savedRules.last?.createdAt, first.createdAt)
        XCTAssertEqual(deps.saveReminder.savedReminders, [
            RecurringReminder(ruleId: first.id, isEnabled: true, timeOfDayMinutes: RecurringReminder.defaultTimeOfDayMinutes)
        ])
        XCTAssertNil(sut.failureMessage)
        XCTAssertTrue(sut.didFinish)
    }

    func testSaveFailure_ShowsTheToast_StaysOpen_NoGeneratorRun() async throws {
        let deps = makeDeps()
        deps.save.error = MockRepeatError.failed
        let sut = await makeValidNewRule(deps)

        await sut.save()

        XCTAssertEqual(sut.failureMessage, Strings.Common.repeatSaveFailed)
        XCTAssertFalse(sut.didFinish)
        XCTAssertFalse(sut.isSaving)
        XCTAssertEqual(deps.recorder.errors.count, 1)
        // Nothing to wait for: give a fire-and-forget generator task the chance to run.
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(deps.runner.runNowCount, 0)
    }

    // MARK: - Create as decides the scope

    func testEditTransactionRule_SwitchedToDraft_AsksFirstThenMovesItToThisIPhone() async throws {
        let deps = makeDeps()
        deps.getRules.rules = [makeAutomaticRule()]
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        sut.repeatSettings.setCreateAs(.draft)
        await sut.save()

        XCTAssertEqual(sut.makeDraftConfirmation, "Groceries")
        XCTAssertTrue(deps.save.savedRules.isEmpty, "nothing saved before the confirmation")
        XCTAssertFalse(sut.didFinish)

        await sut.confirmMakeDraft()

        let saved = try XCTUnwrap(deps.save.savedRules.first)
        XCTAssertNil(sut.makeDraftConfirmation)
        XCTAssertEqual(saved.id, "rule-1")
        XCTAssertEqual(saved.scope, .private)
        XCTAssertFalse(saved.addAutomatically)
        XCTAssertTrue(sut.didFinish)
    }

    func testEditTransactionRule_MakeDraftCancelled_SavesNothing() async {
        let deps = makeDeps()
        deps.getRules.rules = [makeAutomaticRule()]
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        sut.repeatSettings.setCreateAs(.draft)
        await sut.save()
        sut.makeDraftConfirmation = nil

        XCTAssertTrue(deps.save.savedRules.isEmpty)
        XCTAssertFalse(sut.didFinish)
    }

    func testEditDraftRule_SwitchedToTransaction_MovesItToTheSpaceWithoutAsking() async throws {
        let deps = makeDeps()
        var rule = makeRule(scope: .private)
        rule.amount = 900
        deps.getRules.rules = [rule]
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        sut.repeatSettings.setCreateAs(.transaction)
        await sut.save()

        let saved = try XCTUnwrap(deps.save.savedRules.first)
        XCTAssertNil(sut.makeDraftConfirmation)
        XCTAssertEqual(saved.scope, .shared)
        XCTAssertTrue(saved.addAutomatically)
        XCTAssertTrue(sut.didFinish)
    }

    func testEditTransactionRule_KeptTransaction_SavesWithoutAsking() async {
        let deps = makeDeps()
        deps.getRules.rules = [makeAutomaticRule()]
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        await sut.save()

        XCTAssertNil(sut.makeDraftConfirmation)
        XCTAssertEqual(deps.save.savedRules.first?.scope, .shared)
    }

    // MARK: - Edit

    func testEdit_PrefillsFromTheRuleAndItsReminder() async throws {
        let deps = makeDeps()
        var rule = makeRule(scope: .private)
        rule.type = .income
        rule.categoryId = "cat-salary"
        rule.amount = 2_500
        rule.tags = ["work"]
        rule.frequency = .weekly
        rule.interval = 2
        rule.endDate = RecurringUITestClock.day(2027, 6, 30)
        deps.getRules.rules = [rule]
        deps.getReminder.reminder = RecurringReminder(ruleId: "rule-1", isEnabled: true, timeOfDayMinutes: 18 * 60 + 30)
        let sut = makeSut(deps, ruleId: "rule-1")
        XCTAssertTrue(sut.isLoading)

        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        XCTAssertEqual(sut.title, Strings.Recurring.formEditTitle)
        XCTAssertEqual(sut.type, .income)
        XCTAssertEqual(sut.name, "Groceries")
        XCTAssertEqual(sut.amount, Amount(2_500))
        XCTAssertEqual(sut.accountId, "acc-1")
        XCTAssertEqual(sut.tags, ["work"])
        XCTAssertEqual(sut.repeatSettings.frequency, .repeats(.weekly))
        XCTAssertEqual(sut.repeatSettings.interval, 2)
        XCTAssertEqual(sut.repeatSettings.createAs, .draft)
        XCTAssertTrue(sut.repeatSettings.remindsOnDueDay)
        XCTAssertEqual(sut.repeatSettings.settings?.reminderTimeOfDayMinutes, 18 * 60 + 30)
        XCTAssertEqual(sut.repeatSettings.settings?.endDate, RecurringUITestClock.day(2027, 6, 30))
        XCTAssertEqual(CalendarDay(sut.repeatSettings.startDate, in: RecurringUITestClock.calendar), rule.startDate)
    }

    func testEdit_SaveKeepsIdCreatedAtAndSkippedDays_TurnsReminderOff() async throws {
        let deps = makeDeps()
        var rule = makeRule(scope: .private)
        rule.skippedDates = [RecurringUITestClock.day(2026, 10, 1)]
        deps.getRules.rules = [rule]
        deps.getReminder.reminder = RecurringReminder(ruleId: "rule-1", isEnabled: true)
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        await sut.repeatSettings.setRemindsOnDueDay(false)
        await sut.save()

        let saved = try XCTUnwrap(deps.save.savedRules.first)
        XCTAssertEqual(saved.id, "rule-1")
        XCTAssertEqual(saved.createdAt, rule.createdAt)
        XCTAssertEqual(saved.skippedDates, rule.skippedDates)
        XCTAssertEqual(deps.saveReminder.savedReminders.map(\.isEnabled), [false], "the stored reminder is turned off")
    }

    func testEdit_RuleGone_ClosesTheForm_WithAToastOnTheList() async {
        let deps = makeDeps()
        let feedback = deps.feedbackChannel
        let sut = makeSut(deps, ruleId: "missing")

        await sut.load()

        XCTAssertTrue(sut.didFinish)
        XCTAssertFalse(sut.isLoading)
        XCTAssertEqual(feedback.takeMessage(), Strings.Recurring.openFailed)
        XCTAssertNil(sut.failureMessage, "the form closes; the list shows the toast")
    }

    func testEdit_LoadFails_ClosesTracks_WithAToastOnTheList() async {
        let deps = makeDeps()
        deps.getRules.error = MockRepeatError.failed
        let feedback = deps.feedbackChannel
        let sut = makeSut(deps, ruleId: "rule-1")

        await sut.load()

        XCTAssertTrue(sut.didFinish)
        XCTAssertEqual(deps.recorder.errors.count, 1)
        XCTAssertEqual(feedback.takeMessage(), Strings.Recurring.openFailed)
    }

    func testEdit_RuleFromANewerApp_ClosesWithAToastOnTheList() async {
        let deps = makeDeps()
        var rule = makeAutomaticRule()
        rule.frequency = RecurrenceFrequency(storedValue: "fortnightly")
        deps.getRules.rules = [rule]
        let feedback = deps.feedbackChannel
        let sut = makeSut(deps, ruleId: "rule-1")

        await sut.load()

        XCTAssertTrue(sut.didFinish)
        XCTAssertEqual(feedback.takeMessage(), Strings.Recurring.openFailed)
    }

    func testEdit_Opened_SendsNothingToTheList() async {
        let deps = makeDeps()
        deps.getRules.rules = [makeRule(scope: .private)]
        let feedback = deps.feedbackChannel
        let sut = makeSut(deps, ruleId: "rule-1")

        await sut.load()

        XCTAssertFalse(sut.didFinish)
        XCTAssertNil(feedback.takeMessage())
    }

    func testEdit_CancelledFirstLoad_NextStartLoadsTheRule() async throws {
        let deps = makeDeps()
        deps.getRules.rules = [makeRule(scope: .private)]
        deps.getRules.error = CancellationError()
        let sut = makeSut(deps, ruleId: "rule-1")

        await sut.load()

        XCTAssertTrue(sut.isLoading, "a cancelled load leaves the form loading, not blank")
        XCTAssertFalse(sut.isValid)
        XCTAssertFalse(sut.didFinish)
        XCTAssertTrue(deps.recorder.errors.isEmpty, "cancellation isn't an error")
        await sut.save()
        XCTAssertTrue(deps.save.savedRules.isEmpty, "a blank form can't save a new rule")

        // The view's `.task` runs again.
        deps.getRules.error = nil
        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        XCTAssertEqual(sut.name, "Groceries")
        await sut.save()
        XCTAssertEqual(deps.save.savedRules.map(\.id), ["rule-1"], "the edited rule, not a duplicate")
    }

    func testEdit_LoadAgainAfterAFinishedLoad_KeepsWhatTheUserEntered() async {
        let deps = makeDeps()
        deps.getRules.rules = [makeRule(scope: .private)]
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()
        await waitUntil { sut.isValid }
        XCTAssertEqual(sut.accountId, "acc-1")
        sut.name = "Market"
        sut.setAccount(accountId: "acc-2")

        // The view's `.task` runs again when the account picker closes.
        await sut.load()

        XCTAssertEqual(sut.name, "Market")
        XCTAssertEqual(sut.accountId, "acc-2")
    }

    func testEdit_CancelledReminderRead_AppliesNothing_NextStartLoadsIt() async {
        let deps = makeDeps()
        deps.getRules.rules = [makeRule(scope: .private)]
        deps.getReminder.reminder = RecurringReminder(ruleId: "rule-1", isEnabled: true)
        deps.getReminder.error = CancellationError()
        let sut = makeSut(deps, ruleId: "rule-1")

        await sut.load()

        XCTAssertTrue(sut.isLoading, "Remind me isn't shown as off when it wasn't read")
        XCTAssertNotEqual(sut.name, "Groceries", "nothing is applied")
        XCTAssertTrue(deps.recorder.errors.isEmpty)

        deps.getReminder.error = nil
        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        XCTAssertTrue(sut.repeatSettings.remindsOnDueDay)
    }

    func testEdit_ReminderReadFails_ShowsRemindMeOffAndTracks() async {
        let deps = makeDeps()
        deps.getRules.rules = [makeRule(scope: .private)]
        deps.getReminder.error = MockRepeatError.failed
        let sut = makeSut(deps, ruleId: "rule-1")

        await sut.load()
        await waitUntil { !sut.isLoading && sut.isValid }

        XCTAssertFalse(sut.repeatSettings.remindsOnDueDay)
        XCTAssertEqual(deps.recorder.errors.count, 1)
    }

    // MARK: - Delete

    func testDeleteFromTheForm_AsksThenDeletesAndCloses() async {
        let deps = makeDeps()
        deps.getRules.rules = [makeRule(scope: .private)]
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()

        sut.requestDelete()
        XCTAssertTrue(sut.isConfirmingDelete)
        await sut.confirmDelete()

        XCTAssertEqual(deps.delete.deletedIds, ["rule-1"])
        XCTAssertTrue(sut.didFinish)
    }

    func testDeleteFailure_ShowsTheToast_StaysOpenAndTracks() async {
        let deps = makeDeps()
        deps.delete.error = MockRepeatError.failed
        deps.getRules.rules = [makeRule(scope: .private)]
        let sut = makeSut(deps, ruleId: "rule-1")
        await sut.load()

        await sut.confirmDelete()

        XCTAssertFalse(sut.didFinish)
        XCTAssertEqual(deps.recorder.errors.count, 1)
        XCTAssertEqual(sut.failureMessage, Strings.Recurring.deleteFailed)
    }
}

// MARK: - Private Methods

private extension RecurringRuleFormViewModelTests {
    func makeDeps() -> TestRecurringRuleFormDeps {
        let deps = TestRecurringRuleFormDeps()
        deps.accounts.send([
            Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "EUR"),
            Account(id: "acc-2", name: "Bank", type: .bankAccount, currencyCode: "EUR")
        ])
        deps.categories.send([
            SpendingCategory(id: "cat-food", name: "Food", icon: "salad", type: .expense),
            SpendingCategory(id: "cat-salary", name: "Salary", icon: "briefcase", type: .income)
        ])
        return deps
    }

    func makeSut(
        _ deps: TestRecurringRuleFormDeps,
        ruleId: String? = nil
    ) -> RecurringRuleFormViewModel {
        let sut = RecurringRuleFormViewModel(
            deps: deps,
            ruleId: ruleId,
            calendar: RecurringUITestClock.calendar,
            locale: RecurringUITestClock.locale,
            now: { RecurringUITestClock.now }
        )
        // The view's `.task`.
        let following = Task { await sut.observeLookups() }
        addTeardownBlock { following.cancel() }
        return sut
    }

    /// A new rule with an account and a category, ready to save.
    func makeValidNewRule(_ deps: TestRecurringRuleFormDeps) async -> RecurringRuleFormViewModel {
        let sut = makeSut(deps)
        await sut.load()
        sut.setCategory(categoryId: "cat-food")
        await waitUntil { sut.isValid && sut.accountId != nil }
        return sut
    }

    /// A shared rule that adds its transactions automatically (Create as Transaction).
    func makeAutomaticRule() -> RecurringRule {
        var rule = makeRule(scope: .shared)
        rule.amount = 900
        rule.addAutomatically = true
        return rule
    }

    func makeRule(scope: RecurringRule.Scope) -> RecurringRule {
        RecurringRule(
            id: "rule-1",
            scope: scope,
            type: .expense,
            amount: nil,
            accountId: "acc-1",
            categoryId: "cat-food",
            description: "Groceries",
            frequency: .monthly,
            startDate: RecurringUITestClock.day(2026, 10, 5),
            generateFrom: RecurringUITestClock.day(2026, 10, 5),
            createdAt: Date(timeIntervalSince1970: 1_790_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_790_000_000)
        )
    }
}
