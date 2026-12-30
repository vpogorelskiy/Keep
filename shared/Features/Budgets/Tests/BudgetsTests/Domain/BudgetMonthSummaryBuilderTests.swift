@testable import Budgets
import BudgetsApi
import CoreDomain
import XCTest

final class BudgetMonthSummaryBuilderTests: XCTestCase {
    // MARK: - Counting

    func testExpenseCountsInMostSpecificPlannedCategory() {
        let plan = [
            BudgetLine.category("food", amount: 500, currencyCode: "USD"),
            BudgetLine.category("cafe", amount: 100, currencyCode: "USD"),
            BudgetLine.other(amount: 200, currencyCode: "USD")
        ]
        let output = build(plan: plan, totals: [
            expense("cafe", 40),      // own line
            expense("groceries", 60), // child of food, no own line → food
            expense("food", 10),      // parent itself
            expense("transport", 25), // unplanned → everything else
            expense(nil, 5)           // uncategorized → everything else
        ])
        let lines = linesById(output)
        XCTAssertEqual(lines["cafe"]?.spent, 40)
        XCTAssertEqual(lines["food"]?.spent, 70)
        XCTAssertEqual(lines[BudgetLine.otherId]?.spent, 30)
        XCTAssertEqual(output.summary.spent, 140)
    }

    func testLineOfDeletedCategoryIsHiddenAndItsSpendingGoesToEverythingElse() {
        let plan = [
            BudgetLine.category("gone", amount: 100, currencyCode: "USD"),
            BudgetLine.other(amount: 200, currencyCode: "USD")
        ]
        let output = build(plan: plan, totals: [expense("gone", 30)])
        XCTAssertNil(linesById(output)["gone"])
        XCTAssertEqual(output.orphanLineIds, ["gone"])
        XCTAssertEqual(linesById(output)[BudgetLine.otherId]?.spent, 30)
    }

    // MARK: - Totals

    func testPlanTotalsAndSavings() {
        let plan = [
            BudgetLine.income(amount: 4200, currencyCode: "USD"),
            BudgetLine.category("food", amount: 2350, currencyCode: "USD"),
            BudgetLine.other(amount: 750, currencyCode: "USD")
        ]
        let output = build(plan: plan, totals: [expense("food", 1000), income(3900)])
        let monthPlan = output.summary.plan
        XCTAssertEqual(monthPlan?.plannedSpending, 3100)
        XCTAssertEqual(monthPlan?.plannedSavings, 1100)
        XCTAssertEqual(monthPlan?.leftToSpend, 2100)
        XCTAssertEqual(output.summary.incomeReceived, 3900)
        XCTAssertEqual(output.summary.actualSavings, 2900)
    }

    func testWithoutIncomeLinePlannedSavingsIsNil() {
        let output = build(plan: [BudgetLine.other(amount: 100, currencyCode: "USD")], totals: [])
        XCTAssertNil(output.summary.plan?.expectedIncome)
        XCTAssertNil(output.summary.plan?.plannedSavings)
    }

    func testWithoutPlanThereIsNoPlanButResultsAreComputed() {
        let output = build(plan: [], totals: [expense("food", 12.4), income(100)])
        XCTAssertNil(output.summary.plan)
        XCTAssertEqual(output.summary.spent, 12)
        XCTAssertEqual(output.summary.incomeReceived, 100)
    }

    // MARK: - Currency

    func testOtherCurrenciesAreConvertedWithCrossRates() {
        let plan = [BudgetLine.category("food", amount: 100, currencyCode: "EUR"), BudgetLine.other(amount: 0, currencyCode: "USD")]
        let output = build(
            plan: plan,
            totals: [expense("food", 50, account: "eurAccount")],
            accounts: ["eurAccount": "EUR"],
            rates: ["USD": 1, "EUR": 0.5]
        )
        // 100 EUR = 200 USD planned, 50 EUR = 100 USD spent.
        XCTAssertEqual(linesById(output)["food"]?.planned, 200)
        XCTAssertEqual(linesById(output)["food"]?.spent, 100)
        XCTAssertTrue(output.missingRateCodes.isEmpty)
    }

    func testMissingRateConvertsOneToOneAndIsReported() {
        let output = build(
            plan: [BudgetLine.other(amount: 100, currencyCode: "USD")],
            totals: [expense("food", 30, account: "xyz")],
            accounts: ["xyz": "XYZ"],
            rates: ["USD": 1]
        )
        XCTAssertEqual(output.summary.spent, 30)
        XCTAssertEqual(output.missingRateCodes, ["XYZ"])
    }

    // MARK: - Rounding and states

    func testFullySpentRoundedLineIsNormal() {
        let output = build(
            plan: [BudgetLine.category("rent", amount: 1200, currencyCode: "USD"), BudgetLine.other(amount: 0, currencyCode: "USD")],
            totals: [expense("rent", 1200.4)]
        )
        let rent = linesById(output)["rent"]
        XCTAssertEqual(rent?.spent, 1200)
        XCTAssertEqual(rent?.state, .normal)
        XCTAssertEqual(rent?.remaining, 0)
    }

    func testRoundingUpPastPlanIsOver() {
        let output = build(
            plan: [BudgetLine.category("rent", amount: 1200, currencyCode: "USD"), BudgetLine.other(amount: 0, currencyCode: "USD")],
            totals: [expense("rent", 1200.6)]
        )
        XCTAssertEqual(linesById(output)["rent"]?.state, .over)
        XCTAssertEqual(linesById(output)["rent"]?.remaining, -1)
    }

    func testWarningOnlyBelowPlanAboveEightyPercentAndAheadOfPace() {
        let plan = [
            BudgetLine.category("groceries", amount: 600, currencyCode: "USD"),
            BudgetLine.category("transport", amount: 250, currencyCode: "USD"),
            BudgetLine.other(amount: 0, currencyCode: "USD")
        ]
        // Nov 19 of 30: pace ≈ 0.63.
        let output = build(plan: plan, totals: [expense("groceries", 520), expense("transport", 130)], now: date(2026, 11, 19))
        XCTAssertEqual(linesById(output)["groceries"]?.state, .warning)
        XCTAssertEqual(linesById(output)["transport"]?.state, .normal)
    }

    func testWarningStartsAtExactlyEightyPercent() {
        let plan = [
            BudgetLine.category("groceries", amount: 500, currencyCode: "USD"),
            BudgetLine.category("transport", amount: 500, currencyCode: "USD"),
            BudgetLine.other(amount: 0, currencyCode: "USD")
        ]
        // Nov 19 of 30: pace ≈ 0.63, so only the 80 % threshold decides.
        let output = build(plan: plan, totals: [expense("groceries", 400), expense("transport", 399)], now: date(2026, 11, 19))
        XCTAssertEqual(linesById(output)["groceries"]?.state, .warning)
        XCTAssertEqual(linesById(output)["transport"]?.state, .normal)
    }

    func testMissingRateOfAPlanLineIsReported() {
        let output = build(
            plan: [BudgetLine.income(amount: 1000, currencyCode: "XYZ"), BudgetLine.other(amount: 100, currencyCode: "USD")],
            totals: [],
            rates: ["USD": 1]
        )
        XCTAssertEqual(output.summary.plan?.expectedIncome, 1000)
        XCTAssertEqual(output.missingRateCodes, ["XYZ"])
    }

    func testPastMonthHasNoWarnings() {
        let plan = [BudgetLine.category("groceries", amount: 600, currencyCode: "USD"), BudgetLine.other(amount: 0, currencyCode: "USD")]
        let output = build(plan: plan, totals: [expense("groceries", 590)], now: date(2026, 12, 5))
        XCTAssertEqual(output.summary.timing, .past)
        XCTAssertEqual(linesById(output)["groceries"]?.state, .normal)
        XCTAssertNil(output.summary.plan?.perDay)
    }

    // MARK: - Timing and per day

    func testPerDayAndPaceInTheCurrentMonth() {
        let plan = [BudgetLine.other(amount: 3100, currencyCode: "USD")]
        let output = build(plan: plan, totals: [expense("food", 2340)], now: date(2026, 11, 19))
        guard case let .current(daysLeft, pace) = output.summary.timing else {
            return XCTFail("Expected the current month")
        }
        XCTAssertEqual(daysLeft, 12)
        XCTAssertEqual(pace, 19.0 / 30.0, accuracy: 0.0001)
        XCTAssertEqual(output.summary.plan?.perDay, 63)
    }

    func testPerDayOnFirstAndLastDay() {
        let plan = [BudgetLine.other(amount: 300, currencyCode: "USD")]
        XCTAssertEqual(build(plan: plan, totals: [], now: date(2026, 11, 1)).summary.plan?.perDay, 10)
        XCTAssertEqual(build(plan: plan, totals: [], now: date(2026, 11, 30)).summary.plan?.perDay, 300)
    }

    func testPerDayIsZeroWhenOverThePlan() {
        let plan = [BudgetLine.other(amount: 100, currencyCode: "USD")]
        XCTAssertEqual(build(plan: plan, totals: [expense("food", 150)], now: date(2026, 11, 10)).summary.plan?.perDay, 0)
    }

    func testFutureMonth() {
        let output = build(plan: [BudgetLine.other(amount: 100, currencyCode: "USD")], totals: [], now: date(2026, 10, 15))
        XCTAssertEqual(output.summary.timing, .future)
    }

    func testLinesAreSortedByUsage() {
        let plan = [
            BudgetLine.category("food", amount: 300, currencyCode: "USD"),
            BudgetLine.category("transport", amount: 250, currencyCode: "USD"),
            BudgetLine.other(amount: 750, currencyCode: "USD")
        ]
        let output = build(plan: plan, totals: [expense("food", 340), expense("transport", 130), expense("misc", 150)])
        XCTAssertEqual(output.summary.plan?.lines.map(\.id), ["food", "transport", BudgetLine.otherId])
    }
}

// MARK: - Private Methods

private extension BudgetMonthSummaryBuilderTests {
    var categories: [SpendingCategory] {
        [
            SpendingCategory(id: "food", name: "Food", type: .expense),
            SpendingCategory(id: "cafe", name: "Cafe", parentCategoryId: "food", type: .expense),
            SpendingCategory(id: "groceries", name: "Groceries", parentCategoryId: "food", type: .expense),
            SpendingCategory(id: "transport", name: "Transport", type: .expense),
            SpendingCategory(id: "rent", name: "Rent", type: .expense),
            SpendingCategory(id: "misc", name: "Misc", type: .expense)
        ]
    }

    func build(
        plan: [BudgetLine],
        totals: [CategoryTotals],
        accounts: [String: String] = [:],
        rates: [String: Double] = ["USD": 1],
        now: Date? = nil
    ) -> BudgetMonthSummaryBuilder.Output {
        BudgetMonthSummaryBuilder(
            plan: plan,
            totals: totals,
            categories: categories,
            accountCurrencies: accounts,
            ratesByCode: rates,
            currencyCode: "USD",
            month: date(2026, 11, 15),
            now: now ?? date(2026, 11, 19),
            calendar: calendar
        ).build()
    }

    func expense(
        _ categoryId: String?,
        _ amount: Decimal,
        account: String = "usd"
    ) -> CategoryTotals {
        CategoryTotals(categoryId: categoryId, accountId: account, income: .zero, expense: Amount(amount))
    }

    func income(_ amount: Decimal) -> CategoryTotals {
        CategoryTotals(categoryId: "salary", accountId: "usd", income: Amount(amount), expense: .zero)
    }

    func linesById(_ output: BudgetMonthSummaryBuilder.Output) -> [String: BudgetMonthSummary.LineProgress] {
        Dictionary((output.summary.plan?.lines ?? []).map { ($0.id, $0) }) { first, _ in first }
    }

    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        return calendar
    }

    func date(
        _ year: Int,
        _ month: Int,
        _ day: Int
    ) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }
}
