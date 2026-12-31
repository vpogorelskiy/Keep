import Analytics
import Assets
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi
import TestSupport
import TransactionsApi
import XCTest
@testable import Recurring

/// Due-day reminders of recurring rules.
@MainActor
final class RecurringReminderSchedulerTests: XCTestCase {
    private var deps: ReminderSchedulerTestDeps!
    private var sut: RecurringReminderScheduler!
    private let today = CalendarDay.day(2026, 11, 16)

    override func setUp() async throws {
        try await super.setUp()
        deps = ReminderSchedulerTestDeps(today: today)
        // 08:00 UTC: today's 09:00 reminder is still ahead.
        deps.setTime(hour: 8)
        sut = RecurringReminderScheduler(deps: deps)
    }

    // MARK: - Content and trigger

    func testNamedRule_remindsTodayAtTheReminderTime_withTheNameOnly() async throws {
        remind(.rent(), atMinutes: 9 * 60 + 30)

        await sut.rescheduleNow()

        let request = try XCTUnwrap(deps.center.requests.first)
        XCTAssertEqual(deps.center.requests.count, 7, "the next 7 occurrences")
        XCTAssertEqual(request.identifier, "recurring-reminder.rule-1.2026-11-16")
        XCTAssertEqual(request.reference, RecurrenceReference(ruleId: "rule-1", occurrenceDay: today))
        XCTAssertEqual(request.body, Strings.Recurring.reminderDue("Rent"), "no amount, by decision")
        XCTAssertEqual(request.dateComponents, DateComponents(year: 2026, month: 11, day: 16, hour: 9, minute: 30))
        XCTAssertEqual(request.fireDate, today.startDate(in: deps.clockValue.calendar).addingTimeInterval(9.5 * 3_600))
    }

    func testUnnamedRule_usesTheCategoryName_thenTheType() async throws {
        var unnamed = RecurringRule.rent(id: "rule-1")
        unnamed.description = " "
        // Its category is gone: the type names it.
        var uncategorized = RecurringRule.rent(id: "rule-2", categoryId: "cat-gone")
        uncategorized.description = ""
        remind(unnamed)
        remind(uncategorized)

        await sut.rescheduleNow()

        let bodies = Dictionary(deps.center.requests.map { ($0.reference.ruleId, $0.body) }) { first, _ in first }
        XCTAssertEqual(bodies["rule-1"], Strings.Recurring.reminderDue("Housing"))
        XCTAssertEqual(bodies["rule-2"], Strings.Recurring.reminderDue(Strings.Common.typeName("expense")))
    }

    func testAnyAmountRule_hasTheSameText() async {
        remind(.rent(amount: nil))

        await sut.rescheduleNow()

        XCTAssertEqual(Set(deps.center.requests.map(\.body)), [Strings.Recurring.reminderDue("Rent")])
    }

    // MARK: - Which occurrence

    func testTodaysOccurrenceConfirmed_remindsOfTheNextOne() async {
        let rule = RecurringRule.rent()
        deps.recurring.store.transactions = [rule.occurrenceTransaction(on: today, isDraft: false, createdBy: nil, timeZone: .current)]
        remind(rule)

        await sut.rescheduleNow()

        XCTAssertEqual(firstDays(), ["rule-1": .day(2026, 12, 16)])
    }

    func testTodaysOccurrenceSkippedOrDeleted_remindsOfTheNextOne() async {
        remind(.rent(id: "skipped", skippedDates: [today]))
        let deleted = RecurringRule.rent(id: "deleted", accountId: "acc-2")
        deps.recurring.store.tombstones = [deleted.occurrenceId(on: today)]
        remind(deleted)

        await sut.rescheduleNow()

        XCTAssertEqual(firstDays(), ["skipped": .day(2026, 12, 16), "deleted": .day(2026, 12, 16)])
    }

    func testAutomaticRule_isRemindedAlthoughItsTransactionExists() async {
        let rule = RecurringRule.rent(scope: .shared, addAutomatically: true)
        deps.recurring.store.transactions = [rule.occurrenceTransaction(on: today, isDraft: false, createdBy: nil, timeZone: .current)]
        remind(rule)

        await sut.rescheduleNow()

        XCTAssertEqual(firstDays(), ["rule-1": today])
    }

    func testReminderTimeAlreadyPassedToday_remindsOfTheNextOccurrence() async {
        deps.setTime(hour: 10)
        remind(.rent())

        await sut.rescheduleNow()

        XCTAssertEqual(firstDays(), ["rule-1": .day(2026, 12, 16)])
    }

    func testGenerateFromEndDateAndReminderOff_areRespected() async {
        remind(.rent(id: "later", generateFrom: .day(2027, 1, 1)))
        remind(.rent(id: "ended", endDate: .day(2026, 11, 15)))
        remind(.rent(id: "ends-before-next", endDate: .day(2026, 12, 1)), isEnabled: false)

        await sut.rescheduleNow()

        XCTAssertEqual(Set(deps.center.requests.map(\.reference.ruleId)), ["later"])
        XCTAssertEqual(deps.center.requests.first?.identifier, "recurring-reminder.later.2027-01-16")
    }

    func testAtMost60_soonestFirst() async {
        for index in 0..<65 {
            remind(.rent(id: String(format: "r%02d", index), frequency: .daily, startDate: today), atMinutes: 9 * 60 + index)
        }

        await sut.rescheduleNow()

        XCTAssertEqual(deps.center.requests.count, 60)
        XCTAssertEqual(Set(deps.center.requests.map(\.reference.ruleId)), Set((0..<60).map { String(format: "r%02d", $0) }))
        XCTAssertEqual(Set(deps.center.requests.map(\.reference.occurrenceDay)), [today], "today's reminders are the soonest")
    }

    func testDailyRule_schedulesTheNextSevenDays() async {
        remind(.rent(frequency: .daily, startDate: today))

        await sut.rescheduleNow()

        XCTAssertEqual(deps.center.requests.map(\.reference.occurrenceDay), (0..<7).map { today.adding(days: $0) })
        XCTAssertEqual(deps.center.requests.last?.identifier, "recurring-reminder.rule-1.2026-11-22")
    }

    func testCapAcrossManyRules_keepsTheSoonestDays() async {
        // 10 daily rules × 7 days = 70 reminders: the 60 kept are days 0–5 of every rule.
        for index in 0..<10 {
            remind(.rent(id: "r\(index)", frequency: .daily, startDate: today))
        }

        await sut.rescheduleNow()

        XCTAssertEqual(deps.center.requests.count, 60)
        XCTAssertEqual(Set(deps.center.requests.map(\.reference.occurrenceDay)), Set((0..<6).map { today.adding(days: $0) }))
        XCTAssertEqual(Set(deps.center.requests.map(\.reference.ruleId)).count, 10)
    }

    func testSkippedDayInsideTheWindow_isLeftOut_andALaterDayTakesItsPlace() async {
        remind(.rent(frequency: .daily, startDate: today, skippedDates: [today.adding(days: 2)]))

        await sut.rescheduleNow()

        XCTAssertEqual(
            deps.center.requests.map(\.reference.occurrenceDay),
            [0, 1, 3, 4, 5, 6, 7].map { today.adding(days: $0) }
        )
    }

    func testEndDateInsideTheWindow_limitsTheReminders() async {
        remind(.rent(frequency: .daily, startDate: today, endDate: today.adding(days: 3)))

        await sut.rescheduleNow()

        XCTAssertEqual(deps.center.requests.map(\.reference.occurrenceDay), (0...3).map { today.adding(days: $0) })
    }

    // MARK: - Rescheduling

    func testRuleDeleted_reminderToggledOff_fileChanged_removeThePendingReminders() async {
        remind(.rent(id: "a"))
        remind(.rent(id: "b", accountId: "acc-2"))
        remind(.rent(id: "c", categoryId: "cat-2"))
        sut.start()
        await waitUntil { self.deps.center.requests.count == 21 }

        deps.recurring.rules.rules.removeAll { $0.id == "a" }
        deps.recurring.rules.subject.send(deps.recurring.rules.rules)
        await waitUntil { Set(self.deps.center.requests.map(\.reference.ruleId)) == ["b", "c"] }

        deps.recurring.reminders.reminders = [RecurringReminder(ruleId: "c", isEnabled: true), RecurringReminder(ruleId: "b", isEnabled: false)]
        deps.recurring.reminders.subject.send(deps.recurring.reminders.reminders)
        await waitUntil { Set(self.deps.center.requests.map(\.reference.ruleId)) == ["c"] }

        // Another file opened / Erase all data: reminder rows and private rules are deleted.
        deps.recurring.reminders.reminders = []
        deps.recurring.reminders.subject.send([])
        await waitUntil { self.deps.center.requests.isEmpty }
    }

    func testTimeChangeAndGeneratorRun_reschedule() async {
        remind(.rent())
        sut.start()
        await waitUntil { self.firstDays() == ["rule-1": self.today] }

        deps.setTime(hour: 10)
        deps.timeChange.send(())
        await waitUntil { self.firstDays() == ["rule-1": .day(2026, 12, 16)] }

        deps.recurring.rules.rules = [.rent(startDate: .day(2026, 1, 20))]
        deps.runCompleted.send(RecurringOccurrencesReport())
        await waitUntil { self.firstDays() == ["rule-1": .day(2026, 11, 20)] }
    }

    func testForegroundAndTimeZoneChange_reschedule() async {
        remind(.rent())
        sut.start()
        await waitUntil { self.firstDays() == ["rule-1": self.today] }

        deps.setTime(hour: 10)
        deps.foreground.send(())
        await waitUntil { self.firstDays() == ["rule-1": .day(2026, 12, 16)] }

        deps.recurring.rules.rules = [.rent(startDate: .day(2026, 1, 20))]
        deps.notifications.post(name: .NSSystemTimeZoneDidChange, object: nil)
        await waitUntil { self.firstDays() == ["rule-1": .day(2026, 11, 20)] }
    }

    func testBurstDuringAReschedule_coalescesIntoOneMore() async {
        deps.center.holdsReads = true
        sut.start()
        await waitUntil { self.deps.center.readCount == 1 }

        for _ in 0..<5 { deps.timeChange.send(()) }
        deps.foreground.send(())
        deps.notifications.post(name: .NSSystemTimeZoneDidChange, object: nil)
        // Let the readers take the triggers while the first reschedule is held.
        try? await Task.sleep(nanoseconds: 50_000_000)
        deps.center.holdsReads = false
        deps.center.releaseHeldRead()

        await waitUntil { self.deps.center.readCount == 2 }
        // Nothing to wait for: no third reschedule may follow.
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(deps.center.readCount, 2)
    }

    func testOnlyOurIdentifiersAreRemoved() async {
        deps.center.otherIdentifiers = ["siri-draft-1"]
        deps.center.staleIdentifiers = ["recurring-reminder.gone.2026-11-16"]
        remind(.rent())

        await sut.rescheduleNow()

        XCTAssertEqual(deps.center.removedIdentifiers, ["recurring-reminder.gone.2026-11-16"])
        XCTAssertEqual(deps.center.otherIdentifiers, ["siri-draft-1"])
        XCTAssertEqual(deps.center.requests.count, 7)
    }

    func testDenied_schedulesNothing_andRemovesOnlyOurs() async {
        deps.center.otherIdentifiers = ["siri-draft-1"]
        remind(.rent())
        await sut.rescheduleNow()
        XCTAssertEqual(deps.center.requests.count, 7)

        deps.authorization.current = .denied
        await sut.rescheduleNow()

        XCTAssertTrue(deps.center.requests.isEmpty)
        XCTAssertEqual(deps.center.otherIdentifiers, ["siri-draft-1"])
        let permission = await sut.permission()
        XCTAssertEqual(permission, .denied)
    }

    func testRequestPermission_asksThenSchedules() async {
        deps.authorization.current = .notDetermined
        deps.authorization.afterRequest = .allowed
        remind(.rent())
        await sut.rescheduleNow()
        XCTAssertTrue(deps.center.requests.isEmpty)

        let permission = await sut.requestPermission()

        XCTAssertEqual(permission, .allowed)
        XCTAssertEqual(deps.authorization.fullRequests, 1)
        XCTAssertEqual(deps.center.requests.count, 7)
    }

    func testPermissionUpdates_reportTheChangeOnReturnFromTheSettings() async {
        deps.authorization.current = .denied
        sut.start()
        await sut.rescheduleNow()
        var reads: [RecurringReminderPermission] = []
        let updates = sut.permissionUpdates()
        let reader = Task { for await permission in updates { reads.append(permission) } }
        defer { reader.cancel() }

        deps.authorization.current = .quiet
        deps.foreground.send(())

        await waitUntil { reads.last == .allowed }
    }

    func testReadFailure_keepsThePendingReminders_andTracksTheError() async {
        remind(.rent())
        await sut.rescheduleNow()

        deps.recurring.reminders.readError = NSError(domain: "store", code: 1)
        await sut.rescheduleNow()

        XCTAssertEqual(deps.center.requests.count, 7)
        XCTAssertEqual(deps.recurring.recorder.errors.count, 1)
    }

    func testAddFailure_isTracked() async {
        deps.center.addError = NSError(domain: "notifications", code: 1)
        remind(.rent())

        await sut.rescheduleNow()

        XCTAssertTrue(deps.center.requests.isEmpty)
        XCTAssertEqual(deps.recurring.recorder.errors.count, 1, "reported once per reschedule, not per reminder")
    }

    func testDeletedCheckFails_remindsOfToday_andTracksTheError() async {
        deps.recurring.deletedCheckError = NSError(domain: "document", code: 1)
        remind(.rent())

        await sut.rescheduleNow()

        XCTAssertEqual(firstDays(), ["rule-1": today], "remind rather than miss it")
        XCTAssertEqual(deps.recurring.recorder.errors.count, 1)
    }
}

// MARK: - Private Methods

private extension RecurringReminderSchedulerTests {
    func remind(
        _ rule: RecurringRule,
        atMinutes minutes: Int = RecurringReminder.defaultTimeOfDayMinutes,
        isEnabled: Bool = true
    ) {
        deps.recurring.rules.rules.append(rule)
        deps.recurring.reminders.reminders.append(RecurringReminder(ruleId: rule.id, isEnabled: isEnabled, timeOfDayMinutes: minutes))
    }

    /// The earliest pending reminder day of each rule.
    func firstDays() -> [String: CalendarDay] {
        deps.center.requests.reduce(into: [:]) { result, request in
            let day = request.reference.occurrenceDay
            result[request.reference.ruleId] = min(result[request.reference.ruleId] ?? day, day)
        }
    }
}

// MARK: - Fakes

@MainActor
private final class FakeReminderCenter: RecurringReminderNotificationCentering {
    var pending: [String: RecurringReminderRequest] = [:]
    /// Pending requests that aren't reminders (Siri drafts).
    var otherIdentifiers: Set<String> = []
    /// Reminders pending from an earlier run whose rule is gone.
    var staleIdentifiers: Set<String> = []
    var addError: Error?
    /// Suspends the read that starts each reschedule until ``releaseHeldRead()``.
    var holdsReads = false
    /// The number of reschedules started.
    private(set) var readCount = 0
    private(set) var removedIdentifiers: [String] = []
    private var heldRead: CheckedContinuation<Void, Never>?

    var requests: [RecurringReminderRequest] {
        pending.values.sorted { $0.fireDate != $1.fireDate ? $0.fireDate < $1.fireDate : $0.identifier < $1.identifier }
    }

    func pendingRequestIdentifiers() async -> [String] {
        readCount += 1
        if holdsReads {
            await withCheckedContinuation { heldRead = $0 }
        }
        return Array(pending.keys) + Array(otherIdentifiers) + Array(staleIdentifiers)
    }

    func releaseHeldRead() {
        heldRead?.resume()
        heldRead = nil
    }

    func removePendingRequests(identifiers: [String]) {
        removedIdentifiers.append(contentsOf: identifiers)
        for identifier in identifiers {
            pending[identifier] = nil
            otherIdentifiers.remove(identifier)
            staleIdentifiers.remove(identifier)
        }
    }

    func add(_ request: RecurringReminderRequest) async throws {
        if let addError { throw addError }
        pending[request.identifier] = request
    }
}

@MainActor
private final class FakeNotificationAuthorization: NotificationAuthorizing {
    var current: NotificationPermission = .allowed
    /// What the system prompt turns `current` into.
    var afterRequest: NotificationPermission?
    private(set) var fullRequests = 0

    func permission() async -> NotificationPermission { current }
    func requestQuietPermissionIfNeeded() async {}

    func requestFullPermissionIfNeeded() async {
        fullRequests += 1
        if let afterRequest { current = afterRequest }
    }
}

@MainActor
private final class ReminderSchedulerTestDeps: RecurringReminderSchedulerDeps {
    // MARK: - Public Variables

    let recurring: RecurringTestDeps
    let center = FakeReminderCenter()
    let authorization = FakeNotificationAuthorization()
    let runCompleted = EventBroadcast<RecurringOccurrencesReport>()
    let foreground = EventBroadcast<Void>()
    let timeChange = EventBroadcast<Void>()
    let notifications = NotificationCenter()
    var clockValue: FixedRecurringClock

    // MARK: - Constructors

    init(today: CalendarDay) {
        recurring = RecurringTestDeps(today: today)
        clockValue = FixedRecurringClock(today)
        self.today = today
    }

    var recurringRuleRepository: RecurringRuleRepository { recurring.rules }
    var recurringReminderRepository: RecurringReminderRepository { recurring.reminders }
    var getTransactionsUseCase: GetTransactionsUseCase { recurring.getTransactionsUseCase }
    var reminderNotificationCenter: RecurringReminderNotificationCentering { center }
    var notificationAuthorization: any NotificationAuthorizing { authorization }
    var clock: RecurringClock { clockValue }
    var analytics: any AnalyticsService { recurring.recorder }
    var notificationCenter: NotificationCenter { notifications }

    func occurrencesRunCompletions() -> AsyncStream<RecurringOccurrencesReport> { runCompleted.events() }
    func willEnterForeground() -> AsyncStream<Void> { foreground.events() }
    func significantTimeChanges() -> AsyncStream<Void> { timeChange.events() }

    // MARK: - Public Methods

    func setTime(hour: Int) {
        clockValue.now = today.startDate(in: clockValue.calendar).addingTimeInterval(TimeInterval(hour * 3_600))
    }

    func isTransactionDeleted(id: String) async throws -> Bool {
        try await recurring.isTransactionDeleted(id: id)
    }

    func categories() async throws -> [SpendingCategory] {
        [SpendingCategory(id: "cat-1", name: "Housing"), SpendingCategory(id: "cat-2", name: "Food")]
    }

    // MARK: - Private Variables

    private let today: CalendarDay
}
