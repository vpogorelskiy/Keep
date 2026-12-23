@testable import Budgets
import BudgetsApi
import CoreDomain
import CurrenciesApi
import TestSupport
import XCTest

/// Home's This month card: hidden until loaded, the current month, reloads, failures.
@MainActor
final class BudgetMonthCardViewModelTests: XCTestCase {
    /// Stands in for the screen's `.task`.
    private var observation: Task<Void, Never>?

    override func tearDown() {
        observation?.cancel()
        observation = nil
        super.tearDown()
    }

    func testStateIsNilUntilStarted() {
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: StubSummaryUseCase()))
        XCTAssertNil(sut.state, "Home hides the section until the first load")
    }

    func testStartLoadsTheCurrentMonth() async {
        let summary = StubSummaryUseCase()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary), now: { self.november19 })
        appear(sut)
        await waitUntil { sut.state != nil }
        XCTAssertEqual(summary.months.last, november19)
        XCTAssertEqual(sut.state?.showsPlanLink, true)
    }

    func testPlanChangeReloadsWithThePlan() async {
        let deps = TestBudgetDeps(summary: StubSummaryUseCase())
        let sut = BudgetMonthCardViewModel(deps: deps)
        appear(sut)
        await waitUntil { sut.state != nil }
        deps.repository.lines = [BudgetLine.other(amount: 100, currencyCode: "USD")]
        await waitUntil { sut.state?.showsPlanLink == false }
    }

    func testDataChangeReloads() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        appear(sut)
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        deps.currencies.send([Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.9)])

        await waitUntil { summary.months.count > callsAfterStart }
    }

    func testAccountChangeAloneReloads() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        appear(sut)
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        deps.accounts.send([Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD")])

        await waitUntil { summary.months.count > callsAfterStart }
    }

    func testTransactionChangeAloneReloads() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        appear(sut)
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        deps.transactions.send([Transaction(id: "t1", type: .expense, fromAmount: 5, toAmount: 0, fromAccountId: "cash", toAccountId: "", categoryId: "food", date: Date())])

        await waitUntil { summary.months.count > callsAfterStart }
    }

    func testEqualReEmissionDoesNotReload() async throws {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        appear(sut)
        await waitUntil { sut.state != nil }
        await sut.waitForLoad()
        let callsAfterStart = summary.months.count

        // Loading the month republishes the categories unchanged; that must not start another load.
        deps.categories.send(deps.categories.value)
        deps.currencies.send([])

        // Nothing to wait for: give the 300 ms debounce time to fire if it were going to.
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(summary.months.count, callsAfterStart)
    }

    func testBurstOfChangesReloadsOnce() async throws {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        appear(sut)
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        // A sync changes several collections at once.
        deps.categories.send([SpendingCategory(id: "food", name: "Food", type: .expense)])
        deps.currencies.send([Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.9)])
        deps.accounts.send([Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD")])

        await waitUntil { summary.months.count > callsAfterStart }
        // Nothing to wait for: give a second reload time to run if it were going to.
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(summary.months.count, callsAfterStart + 1)
    }

    func testLeavingTheScreenEndsTheStreamsAndDropsAPendingReload() async throws {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        appear(sut)
        await waitUntil { sut.state != nil }
        await sut.waitForLoad()
        let callsAfterStart = summary.months.count

        deps.currencies.send([Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.9)])
        observation?.cancel()

        await waitUntil { deps.currencies.activeStreamCount == 0 && deps.accounts.activeStreamCount == 0 }
        // Nothing to wait for: outlast the 300 ms debounce.
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(summary.months.count, callsAfterStart)
    }

    func testStartingAgainReloads() async {
        let summary = StubSummaryUseCase()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary))
        appear(sut)
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        appear(sut) // Home reappears.

        await waitUntil { summary.months.count > callsAfterStart }
    }

    func testFailedFirstLoadStaysHiddenAndIsTracked() async {
        let summary = StubSummaryUseCase()
        summary.error = NSError(domain: "test", code: 1)
        let analytics = SpyAnalyticsService()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary, analytics: analytics))
        appear(sut)
        await waitUntil { !summary.months.isEmpty }
        await sut.waitForLoad()
        XCTAssertNil(sut.state)
        XCTAssertEqual(analytics.errorEvents.count, 1)
    }

    func testFailedReloadKeepsTheLastMonth() async {
        let summary = StubSummaryUseCase()
        let analytics = SpyAnalyticsService()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary, analytics: analytics))
        appear(sut)
        await waitUntil { sut.state != nil }
        let shown = sut.state
        summary.error = NSError(domain: "test", code: 1)

        sut.reload()
        await sut.waitForLoad()

        XCTAssertEqual(sut.state, shown)
        XCTAssertEqual(analytics.errorEvents.count, 1)
    }
}

// MARK: - Private Methods

private extension BudgetMonthCardViewModelTests {
    /// Follows the data as the view does while it's on screen.
    func appear(_ sut: BudgetMonthCardViewModel) {
        observation?.cancel()
        observation = Task { await sut.observe() }
    }

    var november19: Date { DateComponents(calendar: .current, year: 2026, month: 11, day: 19, hour: 12).date ?? Date() }
}
