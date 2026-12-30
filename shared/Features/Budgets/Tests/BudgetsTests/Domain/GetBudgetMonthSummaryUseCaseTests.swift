import AccountsApi
@testable import Budgets
import BudgetsApi
import CategoriesApi
import CoreDomain
import CurrenciesApi
import TransactionsApi
import XCTest

final class GetBudgetMonthSummaryUseCaseTests: XCTestCase {
    func testReadsTheOverviewSetForTheWholeMonthInTheCalendarsTimeZone() async throws {
        let totals = RecordingCategoryTotals()
        let calendar = tokyoCalendar
        let sut = GetBudgetMonthSummaryUseCaseImpl(deps: TestSummaryDeps(totals: totals), calendar: calendar)

        _ = try await sut.execute(month: date(2026, 11, 15, in: calendar), plan: [])

        let start = date(2026, 11, 1, hour: 0, in: calendar)
        let nextStart = date(2026, 12, 1, hour: 0, in: calendar)
        XCTAssertEqual(totals.predicates, [
            .dateInRange(from: start, to: nextStart.addingTimeInterval(-0.001)),
            .isDraft(false)
        ])
    }

    func testConvertsAccountCurrenciesToTheDefaultCurrency() async throws {
        let totals = RecordingCategoryTotals()
        totals.result = [CategoryTotals(categoryId: "food", accountId: "eur", income: .zero, expense: 50)]
        let deps = TestSummaryDeps(
            totals: totals,
            accounts: [Account(id: "eur", name: "Euro", type: .cash, currencyCode: "EUR")],
            currencies: [
                Currency(id: "USD", name: "Dollar", symbol: "$", country: "US", exchangeRate: 1),
                Currency(id: "EUR", name: "Euro", symbol: "€", country: "EU", exchangeRate: 0.5)
            ]
        )
        let sut = GetBudgetMonthSummaryUseCaseImpl(deps: deps, calendar: tokyoCalendar)

        let summary = try await sut.execute(month: date(2026, 11, 15, in: tokyoCalendar), plan: [])

        XCTAssertEqual(summary.currencyCode, "USD")
        XCTAssertEqual(summary.spent, 100)
    }

    func testAStoreErrorIsThrown() async {
        let totals = RecordingCategoryTotals()
        totals.error = NSError(domain: "test", code: 1)
        let sut = GetBudgetMonthSummaryUseCaseImpl(deps: TestSummaryDeps(totals: totals), calendar: tokyoCalendar)
        do {
            _ = try await sut.execute(month: date(2026, 11, 15, in: tokyoCalendar), plan: [])
            XCTFail("Expected the store error")
        } catch {
            XCTAssertEqual((error as NSError).code, 1)
        }
    }
}

// MARK: - Private Methods

private extension GetBudgetMonthSummaryUseCaseTests {
    /// A zone far from the test machine's, so a device-zone boundary would fail.
    var tokyoCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current
        return calendar
    }

    func date(
        _ year: Int,
        _ month: Int,
        _ day: Int,
        hour: Int = 12,
        in calendar: Calendar
    ) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? Date()
    }
}

// MARK: - Mocks

private final class RecordingCategoryTotals: GetCategoryTotalsUseCase, @unchecked Sendable {
    var result: [CategoryTotals] = []
    var error: Error?
    private(set) var predicates: [TransactionPredicate] = []

    func execute(predicates: [TransactionPredicate]) async throws -> [CategoryTotals] {
        self.predicates = predicates
        if let error { throw error }
        return result
    }
}

private struct StubGetAccountsUseCase: GetAccountsUseCase {
    let accounts: [Account]
    func execute() async throws -> [Account] { accounts }
}

private struct TestSummaryDeps: GetBudgetMonthSummaryUseCaseImplDeps {
    let totals: RecordingCategoryTotals
    var accounts: [Account] = []
    var currencies: [Currency] = [Currency(id: "USD", name: "Dollar", symbol: "$", country: "US", exchangeRate: 1)]

    var getCategoryTotalsUseCase: GetCategoryTotalsUseCase { totals }
    var getCategoriesUseCase: GetCategoriesUseCase { StubGetCategoriesUseCase(categories: []) }
    var getAccountsUseCase: GetAccountsUseCase { StubGetAccountsUseCase(accounts: accounts) }
    var getCurrenciesUseCase: GetCurrenciesUseCase { StubGetCurrenciesUseCase(currencies: currencies) }
    var defaultCurrencyCode: String { "USD" }
}
