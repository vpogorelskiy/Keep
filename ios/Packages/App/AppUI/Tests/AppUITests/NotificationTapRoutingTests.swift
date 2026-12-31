import CoreDomain
import Foundation
import Observation
import RecurringApi
import StorageApi
import TestSupport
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

    func testTapsWhileTheSpaceIsUnavailable_openNothing_andResolveNothing() async throws {
        deps.resolver.target = .draft(id: "d1")
        deps.availability = .unavailable(.sharedFileUnreachable)

        sut.handle(.draft(id: "siri-1"))
        sut.handle(.recurringReminder(try reference()))
        // Asserting that nothing happens: let a resolve task run if one was started.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertNil(sut.targetToOpen)
        XCTAssertTrue(deps.resolver.references.isEmpty)
    }

    func testSiriDraft_opensTheDraft_withoutResolvingAReminder() {
        sut.handle(.draft(id: "siri-1"))

        XCTAssertEqual(sut.targetToOpen, .draft(id: "siri-1"))
        XCTAssertTrue(deps.resolver.references.isEmpty)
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

    func testReminder_opensWhatItResolvesTo() async throws {
        for target in [NotificationTarget.draft(id: "d1"), .transaction(id: "t1"), .unavailable] {
            deps.resolver.target = target

            sut.handle(.recurringReminder(try reference()))

            await waitUntil { self.sut.targetToOpen == target }
            sut.targetOpened()
        }
        XCTAssertEqual(deps.resolver.references, Array(repeating: try reference(), count: 3))
    }

    func testReminder_resolvedToNothing_opensNothing() async throws {
        deps.resolver.target = nil

        sut.handle(.recurringReminder(try reference()))
        await waitUntil { self.deps.resolver.references.count == 1 }
        // Asserting that nothing opens: let the resolve task finish.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertNil(sut.targetToOpen)
    }

    func testNewerTap_winsOverAReminderStillBeingResolved() async throws {
        deps.resolver.target = .transaction(id: "t1")
        deps.resolver.holds = true
        sut.handle(.recurringReminder(try reference()))
        await waitUntil { self.deps.resolver.references.count == 1 }

        sut.handle(.draft(id: "siri-1"))
        deps.resolver.release()
        // Asserting that the older tap opens nothing: let its task finish.
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(sut.targetToOpen, .draft(id: "siri-1"))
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
    func reference() throws -> RecurrenceReference {
        RecurrenceReference(ruleId: "rule-1", occurrenceDay: try XCTUnwrap(day))
    }
}

// MARK: - Fakes

@MainActor
private final class FakeResolveReminder: ResolveRecurringReminderUseCase {
    var target: RecurringReminderTarget?
    /// Suspends `execute` until `release()`.
    var holds = false
    private(set) var references: [RecurrenceReference] = []
    private var held: CheckedContinuation<Void, Never>?

    func execute(reference: RecurrenceReference) async -> RecurringReminderTarget? {
        references.append(reference)
        if holds {
            await withCheckedContinuation { held = $0 }
        }
        return target
    }

    func release() {
        held?.resume()
        held = nil
    }
}

@MainActor
private final class RouterTestDeps: DraftNotificationRouterDeps {
    let resolver = FakeResolveReminder()
    var availability: DocumentAvailability = .available

    var resolveRecurringReminderUseCase: any ResolveRecurringReminderUseCase { resolver }
    var documentAvailability: DocumentAvailability { availability }
}
