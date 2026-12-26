import Analytics
import CoreDomain
import Foundation
import Observation
import RecurringApi
import StorageApi
import TestSupport
import TransactionsApi
import UserNotifications
import XCTest
@testable import AppUI

/// Notification taps: Siri drafts and recurring reminders.
@MainActor
final class DraftNotificationRouterTests: XCTestCase {
    private var deps: RouterTestDeps!
    private var sut: DraftNotificationRouter!
    private let day = CalendarDay(year: 2026, month: 11, day: 16)

    override func setUp() async throws {
        try await super.setUp()
        deps = RouterTestDeps()
        sut = DraftNotificationRouter(deps: deps)
    }

    func testUserInfo_parsesSiriDraftsAndReminders_andIgnoresOthers() throws {
        let reference = RecurrenceReference(ruleId: "rule-1", occurrenceDay: try XCTUnwrap(day))

        XCTAssertEqual(NotificationTap(userInfo: ["draftId": "d1"]), .draft(id: "d1"))
        XCTAssertEqual(NotificationTap(userInfo: RecurringReminderNotification.userInfo(reference)), .recurringReminder(reference))
        XCTAssertNil(NotificationTap(userInfo: ["other": "x"]))
        XCTAssertNil(NotificationTap(userInfo: [RecurringReminderNotification.ruleIdKey: "rule-1"]))
    }

    func testResponse_onlyTheDefaultActionOnOurNotification_isATap() {
        XCTAssertEqual(
            NotificationTap(actionIdentifier: UNNotificationDefaultActionIdentifier, userInfo: ["draftId": "d1"]),
            .draft(id: "d1")
        )
        XCTAssertNil(NotificationTap(actionIdentifier: UNNotificationDismissActionIdentifier, userInfo: ["draftId": "d1"]))
        XCTAssertNil(NotificationTap(actionIdentifier: "custom-action", userInfo: ["draftId": "d1"]))
        XCTAssertNil(NotificationTap(actionIdentifier: UNNotificationDefaultActionIdentifier, userInfo: ["other": "x"]))
    }

    func testTarget_IsGoneOnceOpened() {
        sut.handle(.draft(id: "siri-1"))
        XCTAssertEqual(sut.targetToOpen, .draft(id: "siri-1"))

        sut.targetOpened()

        XCTAssertNil(sut.targetToOpen)
    }

    /// `MainTabView` follows `targetToOpen` with `onChange`, which only sees what Observation tracks.
    func testTap_invalidatesWhatReadTheTarget() {
        let invalidated = expectation(description: "reader of targetToOpen invalidated")
        withObservationTracking {
            _ = sut.targetToOpen
        } onChange: {
            invalidated.fulfill()
        }

        sut.handle(.draft(id: "siri-1"))

        wait(for: [invalidated], timeout: 1)
    }

    /// UIKit traps when `willPresent`'s completion handler runs off the main thread.
    func testNotificationWhileOpen_isShownAsABanner_completedOnTheMainThread() async {
        let completed = expectation(description: "completion handler called")
        let router: DraftNotificationRouter = sut
        DispatchQueue.global().async {
            router.presentWhileOpen { options in
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertEqual(options, [.banner, .list])
                completed.fulfill()
            }
        }

        await fulfillment(of: [completed], timeout: 2)
    }

    func testTapsWhileTheSpaceIsUnavailable_openNothing_andDoNotRunTheGenerator() async throws {
        let rule = try makeRule()
        let id = rule.occurrenceId(on: try XCTUnwrap(day))
        deps.rules = [rule]
        deps.draftIds = [id]
        deps.availability = .unavailable(.sharedFileUnreachable)

        sut.handle(.draft(id: "siri-1"))
        sut.handle(.recurringReminder(RecurrenceReference(ruleId: rule.id, occurrenceDay: try XCTUnwrap(day))))
        // Asserting that nothing happens: let a resolve task run if one was started.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertNil(sut.targetToOpen)
        XCTAssertEqual(deps.occurrences.runCount, 0)
        XCTAssertEqual(deps.ruleReads, 0)
    }

    func testReminder_whenTheSpaceTurnsOutUnavailableDuringTheRun_opensNothing() async throws {
        let rule = try makeRule()
        let id = rule.occurrenceId(on: try XCTUnwrap(day))
        deps.rules = [rule]
        deps.draftIds = [id]
        // The run waited for the open, which failed.
        deps.occurrences.onRun = { self.deps.availability = .unavailable(.timedOut) }

        sut.handle(.recurringReminder(RecurrenceReference(ruleId: rule.id, occurrenceDay: try XCTUnwrap(day))))
        await waitUntil { self.deps.occurrences.runCount == 1 }
        // Asserting that nothing opens: let the resolve task finish.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertNil(sut.targetToOpen)
        XCTAssertEqual(deps.ruleReads, 0)
        XCTAssertTrue(deps.recorder.errors.isEmpty)
    }

    func testSiriDraft_opensTheDraftWithoutRunningTheGenerator() {
        sut.handle(.draft(id: "siri-1"))

        XCTAssertEqual(sut.targetToOpen, .draft(id: "siri-1"))
        XCTAssertEqual(deps.occurrences.runCount, 0)
    }

    /// UIKit traps when a notification response's completion handler runs off the main thread.
    func testTapDeliveredOnABackgroundThread_isHandledAndCompletedOnTheMainThread() async {
        let completed = expectation(description: "completion handler called")
        let router: DraftNotificationRouter = sut
        DispatchQueue.global().async {
            router.deliver(.draft(id: "siri-1")) {
                XCTAssertTrue(Thread.isMainThread)
                completed.fulfill()
            }
        }

        await fulfillment(of: [completed], timeout: 2)
        XCTAssertEqual(sut.targetToOpen, .draft(id: "siri-1"))
    }

    func testIgnoredResponse_stillCompletesOnTheMainThread() async {
        let completed = expectation(description: "completion handler called")
        let router: DraftNotificationRouter = sut
        DispatchQueue.global().async {
            router.deliver(nil) {
                XCTAssertTrue(Thread.isMainThread)
                completed.fulfill()
            }
        }

        await fulfillment(of: [completed], timeout: 2)
        XCTAssertNil(sut.targetToOpen)
    }

    func testReminder_runsTheGenerator_thenOpensTheDraftItMade() async throws {
        let rule = try makeRule()
        let id = rule.occurrenceId(on: try XCTUnwrap(day))
        deps.rules = [rule]
        // The occurrence is created by the run the tap starts (a cold launch).
        deps.occurrences.onRun = { self.deps.draftIds.insert(id) }

        sut.handle(.recurringReminder(RecurrenceReference(ruleId: rule.id, occurrenceDay: try XCTUnwrap(day))))

        await waitUntil { self.sut.targetToOpen == .draft(id: id) }
        XCTAssertEqual(deps.occurrences.runCount, 1)
    }

    func testReminder_withoutADraft_opensTheTransaction() async throws {
        let rule = try makeRule()
        let id = rule.occurrenceId(on: try XCTUnwrap(day))
        deps.rules = [rule]
        deps.transactionIds = [id]

        sut.handle(.recurringReminder(RecurrenceReference(ruleId: rule.id, occurrenceDay: try XCTUnwrap(day))))

        await waitUntil { self.sut.targetToOpen == .transaction(id: id) }
    }

    func testReminder_skippedOrRuleGoneOrReadFails_isUnavailable() async throws {
        let rule = try makeRule()
        deps.rules = [rule]
        let reference = RecurrenceReference(ruleId: rule.id, occurrenceDay: try XCTUnwrap(day))

        sut.handle(.recurringReminder(reference))
        await waitUntil { self.sut.targetToOpen == .unavailable }

        sut.targetOpened()
        sut.handle(.recurringReminder(RecurrenceReference(ruleId: "gone", occurrenceDay: try XCTUnwrap(day))))
        await waitUntil { self.sut.targetToOpen == .unavailable }

        sut.targetOpened()
        deps.readError = NSError(domain: "store", code: 1)
        sut.handle(.recurringReminder(reference))
        await waitUntil { self.sut.targetToOpen == .unavailable }
        XCTAssertEqual(deps.recorder.errors.count, 1, "a real read failure is tracked")
    }

    func testReminder_cancelledRead_opensNothing_andTracksNoError() async throws {
        let rule = try makeRule()
        let id = rule.occurrenceId(on: try XCTUnwrap(day))
        deps.rules = [rule]
        deps.transactionIds = [id]
        let reference = RecurrenceReference(ruleId: rule.id, occurrenceDay: try XCTUnwrap(day))

        deps.readError = CancellationError()
        sut.handle(.recurringReminder(reference))
        await waitUntil { self.deps.ruleReads == 1 }
        XCTAssertNil(sut.targetToOpen, "a cancelled tap shows no \"Couldn't open\" toast")
        // A newer tap replaces the cancelled one; only its target opens.
        deps.readError = nil
        sut.handle(.recurringReminder(reference))
        await waitUntil { self.sut.targetToOpen == .transaction(id: id) }

        XCTAssertTrue(deps.recorder.errors.isEmpty, "cancellation isn't an error")
    }
}

/// `MainTabView`'s decisions for a tap.
final class NotificationTapNavigatorTests: XCTestCase {
    private let home = NotificationTapNavigator.Presentation(selectedTab: .home, sheet: nil)

    func testTapBeforeOnScreen_isHeldUntilAppear_thenSwitchesToTransactions() {
        var sut = NotificationTapNavigator()

        let whileLaunching = sut.receive(.draft(id: "d1"), current: home)
        XCTAssertEqual(whileLaunching, home, "nothing is presented before the tab view is on screen")

        let appeared = sut.appeared(current: home)
        XCTAssertEqual(appeared.selectedTab, .transactions)
        XCTAssertEqual(appeared.sheet, .transaction(destination: .editDraft(id: "d1")))
        XCTAssertNil(sut.heldTarget)
    }

    func testAppearWithoutATap_changesNothing() {
        var sut = NotificationTapNavigator()

        XCTAssertEqual(sut.appeared(current: home), home)
    }

    func testTapWhileRunning_onAnotherTab_switchesTabAndOpensTheForm() {
        var sut = NotificationTapNavigator()
        _ = sut.appeared(current: home)
        let budget = NotificationTapNavigator.Presentation(selectedTab: .budget, sheet: nil)

        let result = sut.receive(.transaction(id: "t1"), current: budget)

        XCTAssertEqual(result, .init(selectedTab: .transactions, sheet: .transaction(destination: .edit(id: "t1"))))
    }

    func testTapWhileASheetIsOpen_replacesTheSheet() {
        var sut = NotificationTapNavigator()
        _ = sut.appeared(current: home)
        let settingsOpen = NotificationTapNavigator.Presentation(selectedTab: .overview, sheet: .settings)

        let result = sut.receive(.draft(id: "d2"), current: settingsOpen)

        XCTAssertEqual(result, .init(selectedTab: .transactions, sheet: .transaction(destination: .editDraft(id: "d2"))))
    }

    func testUnavailable_showsTheToast_andKeepsTheScreen() {
        var sut = NotificationTapNavigator()
        _ = sut.appeared(current: home)
        let current = NotificationTapNavigator.Presentation(selectedTab: .budget, sheet: .settings)

        let result = sut.receive(.unavailable, current: current)

        XCTAssertEqual(result, .init(selectedTab: .budget, sheet: .settings, showsUnavailableToast: true))
    }
}

// MARK: - Private Methods

private extension DraftNotificationRouterTests {
    func makeRule() throws -> RecurringRule {
        RecurringRule(
            id: "rule-1",
            scope: .private,
            type: .expense,
            amount: Amount(rawValue: 9_000_000),
            accountId: "acc-1",
            categoryId: "cat-1",
            description: "Rent",
            frequency: .monthly,
            startDate: try XCTUnwrap(day)
        )
    }
}

// MARK: - Fakes

@MainActor
private final class FakeOccurrences: RecurringOccurrencesRunning {
    private(set) var runCount = 0
    var onRun: (() -> Void)?

    func runCompletions() -> AsyncStream<RecurringOccurrencesReport> { .finished() }

    func start() {}

    func runNow() async -> RecurringOccurrencesReport {
        runCount += 1
        onRun?()
        return RecurringOccurrencesReport()
    }
}

@MainActor
private final class RouterTestDeps: DraftNotificationRouterDeps {
    let occurrences = FakeOccurrences()
    var rules: [RecurringRule] = []
    var draftIds: Set<String> = []
    var transactionIds: Set<String> = []
    var readError: Error?
    var availability: DocumentAvailability = .available
    private(set) var ruleReads = 0
    let recorder = RouterAnalyticsRecorder()

    var recurringOccurrences: any RecurringOccurrencesRunning { occurrences }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { FakeGetRules(deps: self) }
    var getDraftsUseCase: GetDraftsUseCase { FakeGetDrafts(deps: self) }
    var getTransactionsUseCase: GetTransactionsUseCase { FakeGetTransactions(deps: self) }
    var analytics: any AnalyticsService { recorder }
    var documentAvailability: DocumentAvailability { availability }

    func recordRuleRead() {
        ruleReads += 1
    }
}

private final class RouterAnalyticsRecorder: AnalyticsService, @unchecked Sendable {
    private(set) var errors: [Error] = []

    func track(_ event: AnalyticsEvent) {}
    func recordError(_ error: Error, metadata: [String: String]) { errors.append(error) }
    func setCollectionEnabled(_ enabled: Bool) {}
}

private struct FakeGetRules: GetRecurringRulesUseCase {
    let deps: RouterTestDeps

    func execute() async throws -> RecurringRuleList { .empty }

    func execute(id: String) async throws -> RecurringRule? {
        try await MainActor.run {
            deps.recordRuleRead()
            if let error = deps.readError { throw error }
            return deps.rules.first { $0.id == id }
        }
    }
}

private struct FakeGetDrafts: GetDraftsUseCase {
    let deps: RouterTestDeps

    func execute() async throws -> [TransactionDraft] { [] }

    func execute(id: String) async throws -> TransactionDraft? {
        await MainActor.run {
            guard deps.draftIds.contains(id) else { return nil }
            let transaction = Transaction(id: id, type: .expense, fromAmount: 0, fromAccountId: "acc-1", isDraft: true)
            return TransactionDraft(transaction: transaction, spokenText: "")
        }
    }
}

private struct FakeGetTransactions: GetTransactionsUseCase {
    let deps: RouterTestDeps

    func execute(predicates: [TransactionPredicate]) async throws -> [Transaction] { [] }

    func execute(ids: [String]) async throws -> [Transaction] {
        await MainActor.run {
            ids.filter { deps.transactionIds.contains($0) }
                .map { Transaction(id: $0, type: .expense, fromAmount: 1, fromAccountId: "acc-1") }
        }
    }
}
