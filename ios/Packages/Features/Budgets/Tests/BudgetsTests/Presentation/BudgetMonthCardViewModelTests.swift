@testable import Budgets
import BudgetsApi
import CoreDomain
import CurrenciesApi
import TestSupport
import XCTest

/// Home's This month card: hidden until loaded, the current month, reloads, failures.
@MainActor
final class BudgetMonthCardViewModelTests: XCTestCase {
    func testStateIsNilUntilStarted() {
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: StubSummaryUseCase()))
        XCTAssertNil(sut.state, "Home hides the section until the first load")
    }

    func testStartLoadsTheCurrentMonth() async {
        let summary = StubSummaryUseCase()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary), now: { self.november19 })
        sut.start()
        await waitUntil { sut.state != nil }
        XCTAssertEqual(summary.months.last, november19)
        XCTAssertEqual(sut.state?.showsPlanLink, true)
    }

    func testPlanChangeReloadsWithThePlan() async {
        let deps = TestBudgetDeps(summary: StubSummaryUseCase())
        let sut = BudgetMonthCardViewModel(deps: deps)
        sut.start()
        await waitUntil { sut.state != nil }
        deps.repository.lines = [BudgetLine.other(amount: 100, currencyCode: "USD")]
        await waitUntil { sut.state?.showsPlanLink == false }
    }

    func testDataChangeReloads() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        sut.start()
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        deps.currencies.send([Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.9)])

        await waitUntil { summary.months.count > callsAfterStart }
    }

    func testEqualReEmissionDoesNotReload() async throws {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetMonthCardViewModel(deps: deps)
        sut.start()
        await waitUntil { sut.state != nil }
        await sut.waitForLoad()
        let callsAfterStart = summary.months.count

        // Loading the month republishes the categories unchanged; that must not start another load.
        deps.categories.send(deps.categories.value)
        deps.currencies.send(deps.currencies.value)

        // Nothing to wait for: give the 300 ms debounce time to fire if it were going to.
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(summary.months.count, callsAfterStart)
    }

    func testStartingAgainReloads() async {
        let summary = StubSummaryUseCase()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary))
        sut.start()
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        sut.start() // Home reappears.

        await waitUntil { summary.months.count > callsAfterStart }
    }

    func testFailedFirstLoadStaysHiddenAndIsTracked() async {
        let summary = StubSummaryUseCase()
        summary.error = NSError(domain: "test", code: 1)
        let analytics = SpyAnalyticsService()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary, analytics: analytics))
        sut.start()
        await waitUntil { !summary.months.isEmpty }
        await sut.waitForLoad()
        XCTAssertNil(sut.state)
        XCTAssertEqual(analytics.errorEvents.count, 1)
    }

    func testFailedReloadKeepsTheLastMonth() async {
        let summary = StubSummaryUseCase()
        let analytics = SpyAnalyticsService()
        let sut = BudgetMonthCardViewModel(deps: TestBudgetDeps(summary: summary, analytics: analytics))
        sut.start()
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
    var november19: Date { DateComponents(calendar: .current, year: 2026, month: 11, day: 19, hour: 12).date ?? Date() }
}
