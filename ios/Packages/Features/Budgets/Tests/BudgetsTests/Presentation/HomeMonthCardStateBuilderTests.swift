@testable import Budgets
import BudgetsApi
import CoreDomain
import XCTest

/// Home's This month card: the texts and bar for a month with and without a plan.
final class HomeMonthCardStateBuilderTests: XCTestCase {
    func testWithAPlanShowsWhatIsLeftAndTheDailyAmount() {
        let state = build(currentMonth(spent: 2340))
        XCTAssertFalse(state.showsPlanLink)
        XCTAssertEqual(state.monthName, "November")
        XCTAssertEqual(state.card.value, "$760")
        XCTAssertEqual(state.card.valueStyle, .primary)
        XCTAssertEqual(state.card.caption, "left of $3,100")
        XCTAssertEqual(state.card.reference?.value, "$63")
        XCTAssertEqual(state.card.reference?.caption, "a day")
        XCTAssertEqual(state.card.reference?.style, .primary)
        XCTAssertNil(state.card.footer)
        XCTAssertEqual(state.card.accessibilityLabel, "$760 left of $3,100, $63 a day")
    }

    func testWithAPlanTheBarShowsSpentAgainstThePlanWithThePace() {
        let state = build(currentMonth(spent: 2340))
        XCTAssertEqual(state.card.bar?.fraction ?? 0, 2340.0 / 3100.0, accuracy: 0.0001)
        XCTAssertEqual(state.card.bar?.pace, 0.63)
        XCTAssertEqual(state.card.bar?.style, .accent)
    }

    func testCloseToThePlanAheadOfPaceWarns() {
        let state = build(currentMonth(spent: 2800))
        XCTAssertEqual(state.card.bar?.style, .warning)
    }

    func testOverThePlanShowsTheOverrunAndWhatWasSpent() {
        let state = build(currentMonth(spent: 3260))
        XCTAssertEqual(state.card.value, "$160")
        XCTAssertEqual(state.card.valueStyle, .negative)
        XCTAssertEqual(state.card.caption, "over plan of $3,100")
        XCTAssertEqual(state.card.reference?.value, "$3,260")
        XCTAssertEqual(state.card.reference?.caption, "spent")
        XCTAssertEqual(state.card.bar?.style, .negative)
        XCTAssertGreaterThan(state.card.bar?.fraction ?? 0, 1)
        XCTAssertEqual(state.card.accessibilityLabel, "$160 over plan of $3,100, $3,260 spent")
    }

    func testWithoutADailyAmountThePlanIsShownInstead() {
        let summary = BudgetMonthSummary(
            currencyCode: "USD",
            timing: .past,
            spent: 2340,
            incomeReceived: 3900,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 3100, leftToSpend: 760, perDay: nil, lines: [])
        )
        let state = build(summary)
        XCTAssertEqual(state.card.reference?.value, "$3,100")
        XCTAssertEqual(state.card.reference?.caption, "plan")
    }

    func testWithoutAPlanShowsSpentAndReceivedAndThePlanLink() {
        let summary = BudgetMonthSummary(
            currencyCode: "USD",
            timing: .current(daysLeft: 12, pace: 0.63),
            spent: 2340,
            incomeReceived: 3900,
            plan: nil
        )
        let state = build(summary)
        XCTAssertTrue(state.showsPlanLink)
        XCTAssertEqual(state.card.value, "$2,340")
        XCTAssertEqual(state.card.caption, "spent")
        XCTAssertEqual(state.card.reference?.value, "$3,900")
        XCTAssertEqual(state.card.reference?.caption, "received")
        XCTAssertEqual(state.card.reference?.style, .income)
        XCTAssertNil(state.card.bar)
        XCTAssertEqual(state.card.accessibilityLabel, "$2,340 spent, $3,900 received")
    }
}

// MARK: - Private Methods

private extension HomeMonthCardStateBuilderTests {
    func build(_ summary: BudgetMonthSummary) -> HomeMonthCardState {
        HomeMonthCardStateBuilder(summary: summary, monthName: "November") {
            BudgetMoneyFormatter.format($0, currencyCode: "USD", locale: Locale(identifier: "en_US"))
        }
        .build()
    }

    /// November: 12 days left at 63 % of the month, $3,100 planned spending, $63 a day left.
    func currentMonth(spent: Amount) -> BudgetMonthSummary {
        BudgetMonthSummary(
            currencyCode: "USD",
            timing: .current(daysLeft: 12, pace: 0.63),
            spent: spent,
            incomeReceived: 3900,
            plan: BudgetMonthSummary.Plan(expectedIncome: 4200, plannedSpending: 3100, leftToSpend: 3100 - spent, perDay: 63, lines: [])
        )
    }
}
