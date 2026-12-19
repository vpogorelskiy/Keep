import CoreDomain
import Foundation

/// One month of the budget in the effective default currency, in whole currency units. Built by
/// `BudgetMonthSummaryBuilder` (Budgets) from the store's per-category totals.
public struct BudgetMonthSummary: Equatable, Sendable {
    /// Where the month is relative to today.
    public enum Timing: Equatable, Sendable {
        case past
        /// - Parameters:
        ///   - daysLeft: days left including today.
        ///   - pace: the share of the month that has passed by the end of today (0...1).
        case current(daysLeft: Int, pace: Double)
        case future
    }

    // MARK: - Public Variables

    public let currencyCode: String
    public let timing: Timing
    /// Every expense of the month (each counted once).
    public let spent: Amount
    /// Income transactions of the month.
    public let incomeReceived: Amount
    /// `incomeReceived - spent`.
    public let actualSavings: Amount
    /// Nil without a plan.
    public let plan: Plan?

    // MARK: - Constructors

    public init(
        currencyCode: String,
        timing: Timing,
        spent: Amount,
        incomeReceived: Amount,
        plan: Plan?
    ) {
        self.currencyCode = currencyCode
        self.timing = timing
        self.spent = spent
        self.incomeReceived = incomeReceived
        self.actualSavings = incomeReceived - spent
        self.plan = plan
    }
}

public extension BudgetMonthSummary {
    /// The month measured against the plan.
    struct Plan: Equatable, Sendable {
        // MARK: - Public Variables

        /// Nil when the plan has no income line (e.g. it was deleted on another device).
        public let expectedIncome: Amount?
        /// Category lines plus everything else.
        public let plannedSpending: Amount
        /// `expectedIncome - plannedSpending`; nil without an expected income.
        public let plannedSavings: Amount?
        /// `plannedSpending - spent`; negative when over the plan.
        public let leftToSpend: Amount
        /// Current month only: what's left per remaining day (never below zero).
        public let perDay: Amount?
        /// Category lines and everything else, by usage (highest share first).
        public let lines: [LineProgress]

        // MARK: - Constructors

        public init(
            expectedIncome: Amount?,
            plannedSpending: Amount,
            leftToSpend: Amount,
            perDay: Amount?,
            lines: [LineProgress]
        ) {
            self.expectedIncome = expectedIncome
            self.plannedSpending = plannedSpending
            self.plannedSavings = expectedIncome.map { $0 - plannedSpending }
            self.leftToSpend = leftToSpend
            self.perDay = perDay
            self.lines = lines
        }
    }

    /// One planned line and what was spent against it.
    struct LineProgress: Identifiable, Equatable, Sendable {
        /// Which spending a line counts.
        public enum Target: Equatable, Sendable {
            case category(SpendingCategory)
            case everythingElse
        }

        /// How the line is doing.
        public enum State: Equatable, Sendable {
            case normal
            /// Close to the planned amount and ahead of the month's pace (current month only).
            case warning
            case over
        }

        // MARK: - Public Variables

        /// The line id (`BudgetLine.otherId` for everything else).
        public let id: String
        public let target: Target
        public let planned: Amount
        public let spent: Amount
        public let state: State

        /// `planned - spent`; negative when over.
        public var remaining: Amount { planned - spent }

        /// Spent as a share of planned (may exceed 1); 1 when nothing was planned but something was spent.
        public var fraction: Double {
            guard planned > .zero else { return spent > .zero ? 1 : 0 }
            return NSDecimalNumber(decimal: spent.decimal / planned.decimal).doubleValue
        }

        // MARK: - Constructors

        public init(
            id: String,
            target: Target,
            planned: Amount,
            spent: Amount,
            state: State
        ) {
            self.id = id
            self.target = target
            self.planned = planned
            self.spent = spent
            self.state = state
        }
    }
}
