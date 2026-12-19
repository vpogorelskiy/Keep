import CoreDomain
import Foundation

extension BudgetTabViewState.Bar {
    /// Spent against the planned spending, shared by the Budget tab's Spending card and Home's This
    /// month card. Over the plan: negative; close to it and ahead of pace (current month): warning;
    /// otherwise accent.
    static func spending(
        spent: Amount,
        planned: Amount,
        pace: Double?
    ) -> BudgetTabViewState.Bar {
        let fraction: Double
        if planned > .zero {
            fraction = spent.doubleValue / planned.doubleValue
        } else {
            fraction = spent > .zero ? 1 : 0
        }
        let style: BudgetTabViewState.Style
        if spent > planned {
            style = .negative
        } else if let pace, fraction >= SpendingConstants.warningShare, fraction > pace, spent < planned {
            style = .warning
        } else {
            style = .accent
        }
        return BudgetTabViewState.Bar(fraction: fraction, style: style, pace: pace)
    }
}

// MARK: - Constants

private enum SpendingConstants {
    /// Spent share of the plan from which the bar warns when the month is ahead of pace.
    static let warningShare = 0.8
}
