import Assets
import CoreDomain
import RecurringApi
import TestSupport
import XCTest
@testable import Recurring

/// The Repeat sheet's working copy.
@MainActor
final class RepeatSettingsViewModelTests: XCTestCase {
    // MARK: - Defaults and Never

    func testOpenedWithRepeatOff_StartsMonthlyEveryOne() {
        let sut = makeSut()

        XCTAssertEqual(sut.frequency, .repeats(.monthly))
        XCTAssertEqual(sut.interval, 1)
        XCTAssertNil(sut.endDate)
        XCTAssertEqual(sut.createAs, .draft)
        XCTAssertTrue(sut.keepsAccount)
        XCTAssertTrue(sut.keepsAmount)
        XCTAssertTrue(sut.keepsTags)
        XCTAssertFalse(sut.remindsOnDueDay)
        XCTAssertEqual(sut.settings?.frequency, .monthly)
        XCTAssertEqual(sut.settings?.reminderTimeOfDayMinutes, RecurringReminder.defaultTimeOfDayMinutes, "9:00")
    }

    func testOpenedWithSettings_ShowsThem() {
        let settings = RepeatSettings(
            frequency: .weekly,
            interval: 2,
            endDate: CalendarDay(year: 2027, month: 3, day: 1),
            remindsOnDueDay: true,
            reminderTimeOfDayMinutes: 18 * 60 + 30
        )

        let sut = makeSut(settings: settings)

        XCTAssertEqual(sut.settings, RepeatSettings(
            frequency: .weekly,
            interval: 2,
            endDate: CalendarDay(year: 2027, month: 3, day: 1),
            remindsOnDueDay: true,
            reminderTimeOfDayMinutes: 18 * 60 + 30
        ))
    }

    func testReminder_IsOfferedOnlyWithAScheduler() {
        XCTAssertTrue(makeSut().showsReminder)
        XCTAssertFalse(RepeatSettingsViewModel(reminders: nil, settings: nil, startDate: startDate).showsReminder)
    }

    func testNever_GivesNoSettings_AndHidesTheRest() {
        let sut = makeSut()

        sut.setFrequency(.never)

        XCTAssertNil(sut.settings)
        XCTAssertFalse(sut.isRepeating)
        XCTAssertNil(sut.summary)
        XCTAssertNil(sut.intervalText)
    }

    func testNeverNotOffered_WhenTheOwnerDoesNotAllowIt() {
        let sut = makeSut(allowsNever: false)

        sut.setFrequency(.never)

        XCTAssertEqual(sut.frequency, .repeats(.monthly))
        XCTAssertFalse(sut.frequencyOptions.contains(.never))
    }

    func testFrequencyOptions_NeverThenTheFourFrequencies() {
        XCTAssertEqual(
            makeSut().frequencyOptions,
            [.never, .repeats(.daily), .repeats(.weekly), .repeats(.monthly), .repeats(.yearly)]
        )
    }

    // MARK: - Every and End repeat

    func testInterval_StaysWithinOneToNinetyNine() {
        let sut = makeSut()

        sut.setInterval(0)
        XCTAssertEqual(sut.interval, 1)
        sut.setInterval(150)
        XCTAssertEqual(sut.interval, 99)
    }

    func testLoadedIntervalAboveNinetyNine_IsKept_AndTheRangeGrowsToIt() {
        let sut = makeSut(settings: RepeatSettings(frequency: .monthly, interval: 120))

        XCTAssertEqual(sut.interval, 120, "loading a rule doesn't change it")
        XCTAssertEqual(sut.intervalRange, 1...120)
        XCTAssertEqual(sut.settings?.interval, 120)
        sut.setInterval(500)
        XCTAssertEqual(sut.interval, 120)
        sut.setInterval(50)
        XCTAssertEqual(sut.interval, 50)
    }

    func testIntervalRange_IsOneToNinetyNine_ForUsualRules_AndCappedAtTheScheduleMaximum() {
        XCTAssertEqual(makeSut().intervalRange, 1...99)
        XCTAssertEqual(makeSut(settings: RepeatSettings(frequency: .weekly, interval: 3)).intervalRange, 1...99)
        let tooLarge = makeSut(settings: RepeatSettings(frequency: .weekly, interval: 5_000))
        XCTAssertEqual(tooLarge.intervalRange, 1...RecurrenceSchedule.maximumInterval)
        XCTAssertEqual(tooLarge.interval, RecurrenceSchedule.maximumInterval)
    }

    func testIntervalText_IsPluralAware() {
        let sut = makeSut()
        #if !os(Android)
        // Android's test process has no string catalog, only the default values; the app has it.
        XCTAssertEqual(sut.intervalText, "1 month")
        #endif

        sut.setFrequency(.repeats(.weekly))
        sut.setInterval(3)
        XCTAssertEqual(sut.intervalText, "3 weeks")
    }

    func testEndsOnDate_StartsAYearLater_AndNeverClearsIt() throws {
        let sut = makeSut()

        sut.setEndsOnDate(true)
        XCTAssertEqual(sut.settings?.endDate, CalendarDay(year: 2027, month: 11, day: 16))

        sut.setEndsOnDate(false)
        XCTAssertNil(sut.endDate)
        XCTAssertNil(sut.settings?.endDate)
    }

    func testEndDate_NotBeforeTheStart() throws {
        let sut = makeSut()
        sut.setEndsOnDate(true)

        sut.setEndDate(try date(2026, 10, 1))

        XCTAssertEqual(sut.settings?.endDate, CalendarDay(year: 2026, month: 11, day: 16))
    }

    // MARK: - Summary

    func testSummary_Monthly() {
        XCTAssertEqual(makeSut().summary, "Every month on the 16th. Next: 16 Dec.")
    }

    func testSummary_EveryTwoWeeks() {
        let sut = makeSut()
        sut.setFrequency(.repeats(.weekly))
        sut.setInterval(2)

        XCTAssertEqual(sut.summary, "Every 2 weeks on Monday. Next: 30 Nov.")
    }

    func testSummary_Daily() {
        let sut = makeSut()
        sut.setFrequency(.repeats(.daily))

        XCTAssertEqual(sut.summary, "Every day. Next: 17 Nov.")
    }

    func testSummary_Yearly_NextInAnotherYearShowsTheYear() {
        let sut = makeSut()
        sut.setFrequency(.repeats(.yearly))

        XCTAssertEqual(sut.summary, "Every year on 16 November. Next: 16 Nov 2027.")
    }

    func testSummary_PastStart_NextIsTodayOrLater() throws {
        let sut = makeSut(startDate: try date(2026, 9, 16))

        // Generation starts today, so 16 Oct isn't made; today's occurrence is.
        XCTAssertEqual(sut.summary, "Every month on the 16th. Next: 16 Nov.")
    }

    func testSummary_EndsBeforeTheNext_LeavesNextOut() {
        let sut = makeSut()
        sut.setEndsOnDate(true)
        sut.setEndDate(startDate)

        XCTAssertEqual(sut.summary, "Every month on the 16th.")
    }

    // MARK: - Create as (AC4)

    // MARK: - Keep from this transaction

    func testKeepSwitches_AllOnByDefault_InTheSettings() {
        let sut = makeSut()

        XCTAssertEqual(sut.settings?.keepsAccount, true)
        XCTAssertEqual(sut.settings?.keepsAmount, true)
        XCTAssertEqual(sut.settings?.keepsTags, true)
        XCTAssertTrue(sut.showsKeepAccountAndAmount)
        XCTAssertTrue(sut.isKeepAmountEnabled)
    }

    func testAccountOff_DisablesAmount_AndShowsItOff() {
        let sut = makeSut()

        sut.setKeepsAccount(false)

        XCTAssertFalse(sut.keepsAccount)
        XCTAssertFalse(sut.keepsAmount, "an amount needs an account")
        XCTAssertFalse(sut.isKeepAmountEnabled)
        XCTAssertEqual(sut.settings?.keepsAccount, false)
        sut.setKeepsAmount(true)
        XCTAssertFalse(sut.keepsAmount, "ignored while disabled")
    }

    func testAccountOnAgain_RestoresAmountsPreviousPosition() {
        let sut = makeSut()
        sut.setKeepsAccount(false)
        sut.setKeepsAccount(true)
        XCTAssertTrue(sut.keepsAmount, "was on")

        sut.setKeepsAmount(false)
        sut.setKeepsAccount(false)
        sut.setKeepsAccount(true)

        XCTAssertFalse(sut.keepsAmount, "was off")
        XCTAssertEqual(sut.settings?.keepsAmount, false)
    }

    func testTagsOff_InTheSettings() {
        let sut = makeSut()

        sut.setKeepsTags(false)

        XCTAssertEqual(sut.settings?.keepsTags, false)
    }

    func testCreateAsTransaction_HidesAccountAndAmount_DraftRestoresThem() {
        let sut = makeSut()
        sut.setKeepsAccount(false)

        sut.setCreateAs(.transaction)

        XCTAssertFalse(sut.showsKeepAccountAndAmount)
        XCTAssertEqual(sut.settings?.addAutomatically, true)

        sut.setCreateAs(.draft)

        XCTAssertTrue(sut.showsKeepAccountAndAmount)
        XCTAssertFalse(sut.keepsAccount, "the hidden switch kept its position")
        XCTAssertEqual(sut.settings?.addAutomatically, false)
    }

    func testOpenedWithKeepSettings_ShowsThem() {
        let sut = makeSut(settings: RepeatSettings(frequency: .monthly, keepsAccount: false, keepsAmount: false, keepsTags: false))

        XCTAssertFalse(sut.keepsAccount)
        XCTAssertFalse(sut.keepsTags)
        sut.setKeepsAccount(true)
        XCTAssertFalse(sut.keepsAmount)
    }

    // MARK: - Footnotes

    func testFootnotes_RepeatSheet_PerCreateAsAndAccount() {
        let sut = makeSut()

        XCTAssertEqual(sut.createAsFootnote, Strings.Recurring.footnoteCreateAsDraft)
        #if os(Android)
        let device = "device"
        #else
        let device = "iPhone"
        #endif
        XCTAssertEqual(sut.createAsFootnote, "Only on this \(device). Each draft waits in Transactions until you confirm it.")
        XCTAssertEqual(sut.keepFootnote, "Turned-off fields stay empty in each draft.")
        XCTAssertNil(sut.optionsFootnote)

        sut.setKeepsAccount(false)
        XCTAssertEqual(sut.keepFootnote, "Turned-off fields stay empty in each draft. An amount needs an account for its currency.")

        sut.setCreateAs(.transaction)

        XCTAssertEqual(sut.createAsFootnote, Strings.Recurring.footnoteCreateAsTransaction)
        XCTAssertEqual(sut.createAsFootnote, "Added on its own on the due day, for everyone in this space.")
        XCTAssertEqual(sut.keepFootnote, "Automatic transactions always keep the account and amount.")
        XCTAssertNil(sut.optionsFootnote)
    }

    func testRuleForm_HasNoKeepSection() {
        let sut = makeSut(showsKeepSection: false)

        XCTAssertFalse(sut.showsKeepSection)
        XCTAssertNil(sut.optionsFootnote)
    }

    func testFootnotes_NotificationsOff_ReplacesTheOptionsFootnoteOnly() async {
        let reminders = FakeRemindersScheduling()
        reminders.currentPermission = .denied
        let sut = makeSut(showsKeepSection: false, reminders: reminders)

        await sut.setRemindsOnDueDay(true)

        XCTAssertEqual(sut.optionsFootnote, Strings.Recurring.footnoteNotificationsOff)
        XCTAssertEqual(sut.createAsFootnote, Strings.Recurring.footnoteCreateAsDraft, "the Create as footnote stays")
    }

    // MARK: - Remind me

    func testRemindMe_FirstTurnOn_AsksForPermissionOnce() async {
        let reminders = FakeRemindersScheduling()
        let sut = makeSut(reminders: reminders)

        await sut.setRemindsOnDueDay(true)
        await sut.setRemindsOnDueDay(false)
        await sut.setRemindsOnDueDay(true)

        XCTAssertEqual(reminders.requestCount, 1)
        XCTAssertEqual(sut.permission, .allowed)
        XCTAssertTrue(sut.remindsOnDueDay)
        XCTAssertEqual(sut.settings?.remindsOnDueDay, true)
    }

    func testRemindMe_Denied_StaysOn_WithTheRedFootnote() async {
        let reminders = FakeRemindersScheduling()
        reminders.answer = .denied
        let sut = makeSut(reminders: reminders)

        await sut.setRemindsOnDueDay(true)

        XCTAssertTrue(sut.remindsOnDueDay)
        XCTAssertTrue(sut.isOptionsFootnoteWarning)
        XCTAssertEqual(sut.optionsFootnote, Strings.Recurring.footnoteNotificationsOff)
        XCTAssertFalse(sut.isNotificationsOffAlertPresented, "the user has just answered the system prompt")
    }

    func testRemindMe_TurnedOnWhileNotificationsAreOff_ShowsTheAlert_StaysOn() async {
        let reminders = FakeRemindersScheduling()
        reminders.currentPermission = .denied
        let sut = makeSut(reminders: reminders)

        await sut.setRemindsOnDueDay(true)

        XCTAssertTrue(sut.isNotificationsOffAlertPresented)
        XCTAssertTrue(sut.remindsOnDueDay, "the switch stays on")
        XCTAssertTrue(sut.isOptionsFootnoteWarning, "the red footnote stays")
        XCTAssertEqual(reminders.requestCount, 0, "iOS doesn't ask again once notifications are off")
    }

    func testRemindMe_RefusedAtThePrompt_TurnedOnAgain_ShowsTheAlert() async {
        let reminders = FakeRemindersScheduling()
        reminders.answer = .denied
        let sut = makeSut(reminders: reminders)
        await sut.setRemindsOnDueDay(true)
        await sut.setRemindsOnDueDay(false)
        XCTAssertFalse(sut.isNotificationsOffAlertPresented)

        await sut.setRemindsOnDueDay(true)

        XCTAssertTrue(sut.isNotificationsOffAlertPresented)
        XCTAssertEqual(reminders.requestCount, 1)
    }

    func testRemindMe_TurnedOffOrAllowed_NoAlert() async {
        let reminders = FakeRemindersScheduling()
        reminders.currentPermission = .denied
        let sut = makeSut(reminders: reminders)

        await sut.setRemindsOnDueDay(false)
        XCTAssertFalse(sut.isNotificationsOffAlertPresented, "turning it off says nothing")

        reminders.currentPermission = .allowed
        await sut.setRemindsOnDueDay(true)
        XCTAssertFalse(sut.isNotificationsOffAlertPresented)
        XCTAssertFalse(sut.isOptionsFootnoteWarning)
    }

    func testObservePermission_DeniedButRemindMeOff_NoWarning() async {
        let reminders = FakeRemindersScheduling()
        reminders.currentPermission = .denied
        let sut = makeSut(reminders: reminders)
        let observation = Task { await sut.observePermission() }
        defer { observation.cancel() }

        await waitUntil { sut.permission == .denied }

        XCTAssertFalse(sut.isOptionsFootnoteWarning)
    }

    /// The view doesn't have to do anything for it: behind Android's app lock it stands still.
    func testObservePermission_NotificationsTurnedOnInSettings_ClearsTheWarning() async {
        let reminders = FakeRemindersScheduling()
        reminders.currentPermission = .denied
        let sut = makeSut(settings: RepeatSettings(frequency: .monthly, remindsOnDueDay: true), reminders: reminders)
        let observation = Task { await sut.observePermission() }
        defer { observation.cancel() }
        await waitUntil { sut.isOptionsFootnoteWarning }
        let invalidated = invalidation(of: "the warning") { _ = sut.isOptionsFootnoteWarning }

        reminders.permissionReads.send(.allowed)

        await fulfillment(of: [invalidated], timeout: 2)
        await waitUntil { !sut.isOptionsFootnoteWarning }
        XCTAssertNil(sut.optionsFootnote)
    }

    func testObservePermission_NotificationsTurnedOffInSettings_ShowsTheWarning() async {
        let reminders = FakeRemindersScheduling()
        reminders.currentPermission = .allowed
        let sut = makeSut(settings: RepeatSettings(frequency: .monthly, remindsOnDueDay: true), reminders: reminders)
        let observation = Task { await sut.observePermission() }
        defer { observation.cancel() }
        await waitUntil { sut.permission == .allowed }

        reminders.permissionReads.send(.denied)

        await waitUntil { sut.isOptionsFootnoteWarning }
    }

    /// The permission changed while another screen covered the section and its `.task` was cancelled.
    func testObservePermission_ChangedWhileCovered_IsReadAgain() async {
        let reminders = FakeRemindersScheduling()
        reminders.currentPermission = .denied
        let sut = makeSut(settings: RepeatSettings(frequency: .monthly, remindsOnDueDay: true), reminders: reminders)
        let covered = Task { await sut.observePermission() }
        await waitUntil { sut.isOptionsFootnoteWarning }
        covered.cancel()
        await covered.value

        reminders.currentPermission = .allowed
        let observation = Task { await sut.observePermission() }
        defer { observation.cancel() }

        await waitUntil { !sut.isOptionsFootnoteWarning }
    }

    func testReminderTime_SavedAsMinutes() throws {
        let sut = makeSut()

        sut.setReminderTime(try date(2026, 11, 16, hour: 7, minute: 45))

        XCTAssertEqual(sut.settings?.reminderTimeOfDayMinutes, 7 * 60 + 45)
    }

    // MARK: - Constants

    private enum Constants {
        static let timeZone = TimeZone(identifier: "UTC") ?? .current
    }
}

// MARK: - Private Methods

private extension RepeatSettingsViewModelTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Constants.timeZone
        return calendar
    }

    /// Monday 16 Nov 2026, also "today".
    var startDate: Date {
        CalendarDay(year: 2026, month: 11, day: 16)?.startDate(in: calendar) ?? Date()
    }

    func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 0,
        minute: Int = 0
    ) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
    }

    func makeSut(
        settings: RepeatSettings? = nil,
        startDate: Date? = nil,
        allowsNever: Bool = true,
        showsKeepSection: Bool = true,
        reminders: FakeRemindersScheduling? = nil
    ) -> RepeatSettingsViewModel {
        let today = self.startDate
        return RepeatSettingsViewModel(
            reminders: reminders ?? FakeRemindersScheduling(),
            settings: settings,
            startDate: startDate ?? today,
            allowsNever: allowsNever,
            showsKeepSection: showsKeepSection,
            calendar: calendar,
            locale: Locale(identifier: "en_GB"),
            now: { today }
        )
    }
}
