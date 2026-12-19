import AccountsApi
import Analytics
@testable import Budgets
import BudgetsApi
import CategoriesApi
import Combine
import CoreDomain
import CoreUI
import CurrenciesApi
import TestSupport
import TransactionsApi
import XCTest

@MainActor
final class BudgetViewModelTests: XCTestCase {
    func testStartLoadsTheMonthEvenAfterTheSwitcherWasRead() async {
        let summary = StubSummaryUseCase()
        let sut = BudgetViewModel(deps: TestBudgetDeps(summary: summary))
        _ = sut.dateSwitcherViewModel // The body reads it before `.task` calls start().
        sut.start()
        await waitUntil { sut.state != nil }
        XCTAssertFalse(sut.state?.hasPlan ?? true)
    }

    func testPlanChangeReloadsWithThePlan() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetViewModel(deps: deps)
        sut.start()
        await waitUntil { sut.state != nil }
        deps.repository.lines = [BudgetLine.other(amount: 100, currencyCode: "USD")]
        await waitUntil { sut.state?.hasPlan == true }
        XCTAssertTrue(sut.hasPlan)
    }

    func testWithoutPlanThePreviousMonthIsLoadedToo() async {
        let summary = StubSummaryUseCase()
        let sut = BudgetViewModel(deps: TestBudgetDeps(summary: summary), now: { self.november19 })
        sut.start()
        await waitUntil { sut.state != nil }
        XCTAssertEqual(summary.months, [monthStart(of: november19), monthStart(of: october15)])
    }

    func testWithPlanOnlyTheMonthIsLoaded() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        deps.repository.lines = [BudgetLine.other(amount: 100, currencyCode: "USD")]
        let sut = BudgetViewModel(deps: deps, now: { self.november19 })
        sut.start()
        await waitUntil { sut.state?.hasPlan == true }
        XCTAssertEqual(summary.months.last, monthStart(of: november19))
        XCTAssertFalse(summary.months.contains(monthStart(of: october15)))
    }

    func testMonthSwitchLoadsTheSelectedMonth() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        deps.repository.lines = [BudgetLine.other(amount: 100, currencyCode: "USD")]
        let sut = BudgetViewModel(deps: deps, now: { self.november19 })
        sut.start()
        await waitUntil { sut.state?.hasPlan == true }

        sut.dateSwitcherViewModel.navigateDate(direction: -1)

        await waitUntil { summary.months.last == self.monthStart(of: self.october15) }
        await sut.waitForLoad()
        XCTAssertEqual(sut.selectedPeriod, .containing(october15, kind: .month))
    }

    func testCategoryOrCurrencyChangeReloads() async {
        let summary = StubSummaryUseCase()
        let deps = TestBudgetDeps(summary: summary)
        let sut = BudgetViewModel(deps: deps)
        sut.start()
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        deps.categories.send([SpendingCategory(id: "food", name: "Groceries", type: .expense)])
        await waitUntil { summary.months.count > callsAfterStart }
        let callsAfterCategories = summary.months.count

        deps.currencies.send([Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.9)])
        await waitUntil { summary.months.count > callsAfterCategories }
    }

    func testStartingAgainReloads() async {
        let summary = StubSummaryUseCase()
        let sut = BudgetViewModel(deps: TestBudgetDeps(summary: summary))
        sut.start()
        await waitUntil { sut.state != nil }
        let callsAfterStart = summary.months.count

        sut.start() // The tab reappears.

        await waitUntil { summary.months.count > callsAfterStart }
    }

    func testLoadFailureKeepsTheLastStateAndIsTracked() async {
        let summary = StubSummaryUseCase()
        let analytics = SpyAnalyticsService()
        let deps = TestBudgetDeps(summary: summary, analytics: analytics)
        let sut = BudgetViewModel(deps: deps)
        sut.start()
        await waitUntil { sut.state != nil }
        summary.error = NSError(domain: "test", code: 1)
        sut.reload()
        await sut.waitForLoad()
        XCTAssertNotNil(sut.state)
        XCTAssertEqual(analytics.errorEvents.count, 1)
    }
}

// MARK: - Private Methods

private extension BudgetViewModelTests {
    var november19: Date { DateComponents(calendar: .current, year: 2026, month: 11, day: 19, hour: 12).date ?? Date() }
    var october15: Date { DateComponents(calendar: .current, year: 2026, month: 10, day: 15, hour: 12).date ?? Date() }

    func monthStart(of date: Date) -> Date {
        SelectedPeriod.containing(date, kind: .month).dateRange().0
    }
}
