import Assets
import BudgetsApi
import CoreDomain
import Foundation

/// What Home's This month card shows (Penpot "Home"), already formatted. Built by
/// `HomeMonthCardStateBuilder`.
struct HomeMonthCardState: Equatable {
    // MARK: - Public Variables

    /// "November", in the section header.
    let monthName: String
    /// The figures and bar, laid out like the Budget tab's cards.
    let card: BudgetTabViewState.SummaryCard
    /// "Plan your month ›" under the card: there is no plan yet.
    let showsPlanLink: Bool
}

/// Formats the current month's `BudgetMonthSummary` for Home. Pure, so the texts are unit-tested.
///
/// - With a plan: what's left ("$760" / "left of $3,100") and the daily amount ("$63" / "a day"); over
///   the plan, the overrun ("$160" / "over plan of $3,100") and what was spent. A bar with the pace marker.
/// - Without a plan: spent and received, no bar, and the "Plan your month" link.
struct HomeMonthCardStateBuilder {
    // MARK: - Public Variables

    let summary: BudgetMonthSummary
    let monthName: String
    let money: (Amount) -> String

    // MARK: - Public Methods

    func build() -> HomeMonthCardState {
        guard let plan = summary.plan else {
            return HomeMonthCardState(monthName: monthName, card: withoutPlan(), showsPlanLink: true)
        }
        return HomeMonthCardState(monthName: monthName, card: withPlan(plan), showsPlanLink: false)
    }

    // MARK: - Constants

    private enum Constants {
        static let accessibilitySeparator = ", "
    }
}

// MARK: - Private Methods

private extension HomeMonthCardStateBuilder {
    var pace: Double? {
        if case let .current(_, pace) = summary.timing { return pace }
        return nil
    }

    func withPlan(_ plan: BudgetMonthSummary.Plan) -> BudgetTabViewState.SummaryCard {
        let planned = money(plan.plannedSpending)
        let isOver = plan.leftToSpend < .zero
        let value: String
        let caption: String
        let reference: BudgetTabViewState.Reference
        if isOver {
            value = money(plan.leftToSpend.magnitude)
            caption = Strings.Budgets.overPlanOf(planned)
            reference = BudgetTabViewState.Reference(value: money(summary.spent), caption: Strings.Budgets.spent)
        } else {
            value = money(plan.leftToSpend)
            caption = Strings.Budgets.leftOf(planned)
            // The current month always has a daily amount; any other month shows the plan instead.
            reference = plan.perDay.map { BudgetTabViewState.Reference(value: money($0), caption: Strings.Budgets.aDay) }
                ?? BudgetTabViewState.Reference(value: planned, caption: Strings.Budgets.planCaption)
        }
        return card(
            value: value,
            valueStyle: isOver ? .negative : .primary,
            caption: caption,
            reference: reference,
            bar: .spending(spent: summary.spent, planned: plan.plannedSpending, pace: pace)
        )
    }

    func withoutPlan() -> BudgetTabViewState.SummaryCard {
        card(
            value: money(summary.spent),
            valueStyle: .primary,
            caption: Strings.Budgets.spent,
            reference: BudgetTabViewState.Reference(
                value: money(summary.incomeReceived),
                caption: Strings.Budgets.receivedCaption,
                style: .income
            ),
            bar: nil
        )
    }

    func card(
        value: String,
        valueStyle: BudgetTabViewState.Style,
        caption: String,
        reference: BudgetTabViewState.Reference,
        bar: BudgetTabViewState.Bar?
    ) -> BudgetTabViewState.SummaryCard {
        let spoken = [
            Strings.Budgets.spokenFigure(value, caption),
            Strings.Budgets.spokenFigure(reference.value, reference.caption)
        ]
        return BudgetTabViewState.SummaryCard(
            size: .large,
            value: value,
            valueStyle: valueStyle,
            caption: caption,
            reference: reference,
            bar: bar,
            footer: nil,
            accessibilityLabel: spoken.joined(separator: Constants.accessibilitySeparator)
        )
    }
}
