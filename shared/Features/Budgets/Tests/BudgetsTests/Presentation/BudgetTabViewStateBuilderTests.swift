@testable import Budgets
import BudgetsApi
import CoreDomain
import XCTest

final class BudgetTabViewStateBuilderTests: XCTestCase {
    // MARK: - Current month

    func testCurrentMonthShowsSpentAgainstThePlanWithWhatIsLeft() {
        let state = build(summary: currentMonth(spent: 2340, received: 3900, lines: [
            line("food", planned: 300, spent: 340, state: .over),
            line("rent", planned: 1200, spent: 1200, state: .normal)
        ]))
        XCTAssertTrue(state.hasPlan)
        XCTAssertEqual(state.spending.value, "$2,340")
        XCTAssertEqual(state.spending.caption, "spent")
        XCTAssertEqual(state.spending.reference?.value, "$3,100")
        XCTAssertEqual(state.spending.reference?.caption, "plan")
        XCTAssertEqual(state.spending.footer?.text, "$760 left")
        XCTAssertEqual(state.spending.footer?.detail, "12 days left · $63 a day")
        XCTAssertEqual(state.spending.bar?.pace, 0.63)
        XCTAssertEqual(state.income.value, "$3,900")
        XCTAssertEqual(state.income.caption, "received")
        XCTAssertEqual(state.income.reference?.value, "$4,200")
        XCTAssertEqual(state.income.reference?.caption, "expected")
        XCTAssertEqual(state.lines.map(\.value), ["$40", "$0"])
        XCTAssertEqual(state.lines.map(\.statusWord), ["over", "left"])
        XCTAssertEqual(state.lines.map(\.statusStyle), [.negative, .primary])
        XCTAssertEqual(state.lines.first?.caption, "$340 of $300")
    }

    func testCurrentMonthSavingsAreNeutralWithANotchPastThePlan() {
        let state = build(summary: currentMonth(spent: 2340, received: 3900))
        XCTAssertEqual(state.savings.value, "$1,560")
        XCTAssertEqual(state.savings.valueStyle, .primary)
        XCTAssertEqual(state.savings.caption, "saved so far")
        XCTAssertEqual(state.savings.reference?.value, "$1,100")
        XCTAssertNil(state.savings.footer?.text, "below the plan mid-month is normal")
        XCTAssertEqual(state.savings.bar?.style, .accent)
        XCTAssertEqual(state.savings.bar?.marker, .planNotch(1100.0 / 1560.0))
    }

    func testOverPlanInCurrentMonthShowsTheOverspendWithoutPerDay() {
        let state = build(summary: BudgetMonthSummary(
            currencyCode: "USD",
            timing: .current(daysLeft: 5, pace: 0.8),
            spent: 3200,
            incomeReceived: 0,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 3100, leftToSpend: -100, perDay: 0, lines: [])
        ))
        XCTAssertEqual(state.spending.value, "$3,200")
        XCTAssertEqual(state.spending.footer?.text, "$100 over plan")
        XCTAssertEqual(state.spending.footer?.style, .negative)
        XCTAssertNil(state.spending.footer?.detail)
        XCTAssertEqual(state.spending.bar?.style, .negative)
    }

    // MARK: - Past month savings

    func testPastMonthSavedMoreIsGreenWithANotchAtThePlan() {
        let state = build(summary: pastMonth(spent: 2900, received: 4200))
        XCTAssertEqual(state.spending.footer?.text, "$200 below plan")
        XCTAssertEqual(state.spending.footer?.style, .primary)
        XCTAssertEqual(state.savings.value, "$1,300")
        XCTAssertEqual(state.savings.valueStyle, .income)
        XCTAssertEqual(state.savings.caption, "saved")
        XCTAssertEqual(state.savings.footer?.text, "$200 above plan")
        XCTAssertEqual(state.savings.bar?.fraction ?? 0, 1300.0 / 1100.0, accuracy: 0.0001)
        XCTAssertEqual(state.savings.bar?.marker, .planNotch(1100.0 / 1300.0))
        XCTAssertNil(state.spending.bar?.pace)
    }

    func testPastMonthSavedLessIsAWarning() {
        let state = build(summary: pastMonth(spent: 3260, received: 4200))
        XCTAssertEqual(state.spending.footer?.text, "$160 over plan")
        XCTAssertEqual(state.savings.value, "$940")
        XCTAssertEqual(state.savings.valueStyle, .warning)
        XCTAssertEqual(state.savings.footer?.text, "$160 below plan")
        XCTAssertEqual(state.savings.footer?.style, .warning)
        XCTAssertEqual(state.savings.bar?.style, .warning)
        XCTAssertEqual(state.savings.bar?.marker, BudgetTabViewState.Bar.Marker.none)
    }

    func testPastMonthOverspentShowsANegativeValueAndAZeroMark() {
        let state = build(summary: pastMonth(spent: 4610, received: 4200))
        XCTAssertEqual(state.savings.value, "−$410")
        XCTAssertEqual(state.savings.valueStyle, .negative)
        XCTAssertEqual(state.savings.caption, "spent more than received")
        XCTAssertEqual(state.savings.footer?.text, "$1,510 below plan")
        XCTAssertEqual(state.savings.bar?.style, .negative)
        XCTAssertEqual(state.savings.bar?.marker, .zeroDot(410.0 / 1510.0))
    }

    func testPastMonthOnPlanHasNoSavingsFooter() {
        let state = build(summary: pastMonth(spent: 3100, received: 4200))
        XCTAssertEqual(state.savings.valueStyle, .income)
        XCTAssertNil(state.savings.footer)
    }

    func testPlanWithoutIncomeLineHasNoReferenceOrBars() {
        let state = build(summary: BudgetMonthSummary(
            currencyCode: "USD",
            timing: .past,
            spent: 100,
            incomeReceived: 50,
            plan: BudgetMonthSummary.Plan(expectedIncome: nil, plannedSpending: 200, leftToSpend: 100, perDay: nil, lines: [])
        ))
        XCTAssertNil(state.income.reference)
        XCTAssertNil(state.income.bar)
        XCTAssertNil(state.savings.reference)
        XCTAssertNil(state.savings.bar)
    }

    // MARK: - Without a plan

    func testWithoutPlanComparesWithPreviousMonth() {
        let state = build(
            summary: BudgetMonthSummary(currencyCode: "USD", timing: .current(daysLeft: 12, pace: 0.63), spent: 2340, incomeReceived: 3900, plan: nil),
            previous: BudgetMonthSummary(currencyCode: "USD", timing: .past, spent: 3260, incomeReceived: 4200, plan: nil)
        )
        XCTAssertFalse(state.hasPlan)
        XCTAssertEqual(state.spending.value, "$2,340")
        XCTAssertEqual(state.spending.caption, "spent so far")
        XCTAssertEqual(state.spending.reference?.value, "$3,260")
        XCTAssertEqual(state.spending.reference?.caption, "October")
        XCTAssertEqual(state.income.value, "$3,900")
        XCTAssertEqual(state.income.caption, "received so far")
        XCTAssertEqual(state.income.reference?.value, "$4,200")
        XCTAssertEqual(state.savings.value, "$1,560")
        XCTAssertEqual(state.savings.valueStyle, .primary)
        XCTAssertEqual(state.savings.reference?.value, "$940")
        XCTAssertNil(state.spending.bar)
        XCTAssertTrue(state.lines.isEmpty)
    }

    func testWithoutPlanOrPreviousMonthThereIsNoReference() {
        let state = build(summary: BudgetMonthSummary(currencyCode: "USD", timing: .past, spent: 500, incomeReceived: 300, plan: nil))
        XCTAssertNil(state.spending.reference)
                XCTAssertEqual(state.savings.value, "−$200")
        XCTAssertEqual(state.savings.valueStyle, .negative)
    }

    // MARK: - More states

    func testFutureMonthShowsThePlanWithoutSoFarOrPace() {
        let state = build(summary: BudgetMonthSummary(
            currencyCode: "USD",
            timing: .future,
            spent: 0,
            incomeReceived: 0,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 3100, leftToSpend: 3100, perDay: nil, lines: [])
        ))
        XCTAssertEqual(state.spending.footer?.text, "$3,100 left")
        XCTAssertNil(state.spending.footer?.detail)
        XCTAssertNil(state.spending.bar?.pace)
        XCTAssertEqual(state.savings.caption, "saved")
        XCTAssertEqual(state.savings.valueStyle, .primary)
    }

    func testPastMonthExactlyOnPlanHasNoSpendingFooter() {
        let state = build(summary: pastMonth(spent: 3100, received: 4200))
        XCTAssertNil(state.spending.footer, "no \"$0 below plan\"")
    }

    func testPlanThatSavesNothingHasNoSavingsBar() {
        let state = build(summary: BudgetMonthSummary(
            currencyCode: "USD",
            timing: .past,
            spent: 4000,
            incomeReceived: 4200,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 4200, leftToSpend: 200, perDay: nil, lines: [])
        ))
        XCTAssertEqual(state.savings.reference?.value, "$0")
        XCTAssertNil(state.savings.bar)
        XCTAssertEqual(state.savings.footer?.text, "$200 above plan")
        XCTAssertEqual(state.savings.valueStyle, .income)
    }

    func testOverPlannedIncomeShowsANegativePlanWithoutABar() {
        let state = build(summary: BudgetMonthSummary(
            currencyCode: "USD",
            timing: .past,
            spent: 4500,
            incomeReceived: 4200,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 4600, leftToSpend: 100, perDay: nil, lines: [])
        ))
        XCTAssertEqual(state.savings.reference?.value, "−$400")
        XCTAssertNil(state.savings.bar)
        XCTAssertEqual(state.savings.value, "−$300")
        XCTAssertEqual(state.savings.footer?.text, "$100 above plan")
    }

    func testCurrentMonthNegativeSavingsStayNeutralWithAZeroDot() {
        let state = build(summary: currentMonth(spent: 2340, received: 2000))
        XCTAssertEqual(state.savings.value, "−$340")
        XCTAssertEqual(state.savings.valueStyle, .primary)
        XCTAssertEqual(state.savings.caption, "spent more than received")
        XCTAssertNil(state.savings.footer)
        XCTAssertEqual(state.savings.bar?.style, .accent)
        XCTAssertEqual(state.savings.bar?.marker, .zeroDot(340.0 / 1440.0))
    }

    func testSpendingCloseToThePlanAndAheadOfPaceIsAWarning() {
        let state = build(summary: currentMonth(spent: 2800, received: 3900))
        XCTAssertEqual(state.spending.bar?.style, .warning, "90 % spent at 63 % of the month")
        let onPace = build(summary: currentMonth(spent: 1500, received: 3900))
        XCTAssertEqual(onPace.spending.bar?.style, .accent)
    }

    func testCardsAreSpokenAsFigureAndCaptionPairs() {
        let state = build(summary: currentMonth(spent: 2340, received: 3900))
        XCTAssertEqual(state.spending.accessibilityLabel, "$2,340 spent, $3,100 plan, $760 left, 12 days left, $63 a day")
        XCTAssertEqual(state.income.accessibilityLabel, "$3,900 received, $4,200 expected")
    }

    func testCategoriesHeaderCountsOverAndClose() {
        let state = build(summary: BudgetMonthSummary(
            currencyCode: "USD",
            timing: .current(daysLeft: 12, pace: 0.63),
            spent: 0,
            incomeReceived: 0,
            plan: BudgetMonthSummary.Plan(
                expectedIncome: nil,
                plannedSpending: 0,
                leftToSpend: 0,
                perDay: 0,
                lines: [line("a", planned: 1, spent: 2, state: .over), line("b", planned: 10, spent: 9, state: .warning)]
            )
        ))
        XCTAssertNotNil(state.categoriesHeaderTrailing)
        XCTAssertTrue(state.categoriesHeaderTrailing?.contains("1 over") == true)
        XCTAssertTrue(state.categoriesHeaderTrailing?.contains("1 close") == true)
    }
}

// MARK: - Private Methods

private extension BudgetTabViewStateBuilderTests {
    func build(
        summary: BudgetMonthSummary,
        previous: BudgetMonthSummary? = nil
    ) -> BudgetTabViewState {
        BudgetTabViewStateBuilder(
            summary: summary,
            previous: previous,
            monthName: "November",
            previousMonthName: "October"
        ) { BudgetMoneyFormatter.format($0, currencyCode: "USD", locale: Locale(identifier: "en_US")) }
        .build()
    }

    /// November: 12 days left at 63 % of the month, plan $3,100 of $4,200 income (savings $1,100).
    func currentMonth(
        spent: Amount,
        received: Amount,
        lines: [BudgetMonthSummary.LineProgress] = []
    ) -> BudgetMonthSummary {
        BudgetMonthSummary(
            currencyCode: "USD",
            timing: .current(daysLeft: 12, pace: 0.63),
            spent: spent,
            incomeReceived: received,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 3100, leftToSpend: 3100 - spent, perDay: 63, lines: lines)
        )
    }

    /// October with the same plan (savings $1,100).
    func pastMonth(
        spent: Amount,
        received: Amount
    ) -> BudgetMonthSummary {
        BudgetMonthSummary(
            currencyCode: "USD",
            timing: .past,
            spent: spent,
            incomeReceived: received,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 3100, leftToSpend: 3100 - spent, perDay: nil, lines: [])
        )
    }

    func line(
        _ id: String,
        planned: Amount,
        spent: Amount,
        state: BudgetMonthSummary.LineProgress.State
    ) -> BudgetMonthSummary.LineProgress {
        BudgetMonthSummary.LineProgress(
            id: id,
            target: .category(SpendingCategory(id: id, name: id, type: .expense)),
            planned: planned,
            spent: spent,
            state: state
        )
    }
}
