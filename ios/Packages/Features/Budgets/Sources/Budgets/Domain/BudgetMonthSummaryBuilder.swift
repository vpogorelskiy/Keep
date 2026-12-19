import BudgetsApi
import CoreDomain
import Foundation

/// Builds a `BudgetMonthSummary` from the store's per-category totals of one month. Pure: no I/O.
///
/// Rules (ADR 0042):
/// - Each expense counts once, in the most specific planned category on its category's path
///   (the category itself, else its parent); otherwise in Everything else, uncategorized included.
/// - Lines whose category no longer exists are hidden and their spending goes to Everything else.
/// - Amounts are converted to `currencyCode` with the stored rates (cross rate). Expenses and income
///   are summed exactly, then rounded to whole currency units; each planned amount is rounded per
///   line, and planned spending sums those rounded lines. States compare the rounded values.
struct BudgetMonthSummaryBuilder {
    /// The result and the currency codes that had no usable rate (converted 1:1).
    struct Output: Equatable {
        let summary: BudgetMonthSummary
        let missingRateCodes: Set<String>
        /// Lines hidden because their category doesn't exist (any more).
        let orphanLineIds: Set<String>
    }

    // MARK: - Public Variables

    let plan: [BudgetLine]
    /// Expense and income totals of the month (split parents and drafts already excluded).
    let totals: [CategoryTotals]
    let categories: [SpendingCategory]
    /// Account id → currency code. Totals of unknown accounts count in `currencyCode`.
    let accountCurrencies: [String: String]
    /// Currency code → units per 1 unit of the rates' base (`Currency.exchangeRate`).
    let ratesByCode: [String: Double]
    let currencyCode: String
    /// Any date inside the month.
    let month: Date
    let now: Date
    let calendar: Calendar

    // MARK: - Public Methods

    func build() -> Output {
        var missingRates: Set<String> = []
        let categoriesById = Dictionary(categories.map { ($0.id, $0) }) { first, _ in first }
        let categoryLines = plan.filter { $0.kind == .category }
        let visibleLines = categoryLines.filter { line in line.categoryId.map { categoriesById[$0] != nil } ?? false }
        let flows = monthFlows(
            plannedCategoryIds: Set(visibleLines.compactMap(\.categoryId)),
            categoriesById: categoriesById,
            missing: &missingRates
        )
        let timing = timing()
        let spent = whole(flows.spentTotal)
        let monthPlan = plan.isEmpty ? nil : makePlan(
            visibleLines: visibleLines,
            categoriesById: categoriesById,
            flows: flows,
            timing: timing,
            missing: &missingRates
        )
        return Output(
            summary: BudgetMonthSummary(
                currencyCode: currencyCode,
                timing: timing,
                spent: spent,
                incomeReceived: whole(flows.income),
                plan: monthPlan
            ),
            missingRateCodes: missingRates,
            orphanLineIds: Set(categoryLines.map(\.id)).subtracting(visibleLines.map(\.id))
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let warningShare: Decimal = 0.8
    }
}

// MARK: - Private Methods

private extension BudgetMonthSummaryBuilder {
    /// Spending per planned category, everything else, total spending and income, exact.
    struct Flows {
        var spentByCategory: [String: Decimal] = [:]
        var spentOther: Decimal = 0
        var spentTotal: Decimal = 0
        var income: Decimal = 0
    }

    func makePlan(
        visibleLines: [BudgetLine],
        categoriesById: [String: SpendingCategory],
        flows: Flows,
        timing: BudgetMonthSummary.Timing,
        missing: inout Set<String>
    ) -> BudgetMonthSummary.Plan {
        var progress: [BudgetMonthSummary.LineProgress] = []
        for line in visibleLines {
            guard let categoryId = line.categoryId, let category = categoriesById[categoryId] else { continue }
            progress.append(lineProgress(
                id: line.id,
                target: .category(category),
                planned: whole(convert(line.amount, from: line.currencyCode, missing: &missing)),
                spent: whole(flows.spentByCategory[categoryId] ?? 0),
                timing: timing
            ))
        }
        let otherLine = plan.first { $0.kind == .other }
        progress.append(lineProgress(
            id: BudgetLine.otherId,
            target: .everythingElse,
            planned: otherLine.map { whole(convert($0.amount, from: $0.currencyCode, missing: &missing)) } ?? .zero,
            spent: whole(flows.spentOther),
            timing: timing
        ))
        progress.sort(by: Self.byUsage)
        let plannedSpending = progress.map(\.planned).sum()
        let left = plannedSpending - whole(flows.spentTotal)
        let incomeLine = plan.first { $0.kind == .income }
        return BudgetMonthSummary.Plan(
            expectedIncome: incomeLine.map { whole(convert($0.amount, from: $0.currencyCode, missing: &missing)) },
            plannedSpending: plannedSpending,
            leftToSpend: left,
            perDay: perDay(left: left, timing: timing),
            lines: progress
        )
    }

    func monthFlows(
        plannedCategoryIds: Set<String>,
        categoriesById: [String: SpendingCategory],
        missing: inout Set<String>
    ) -> Flows {
        var flows = Flows()
        for total in totals {
            let sourceCode = accountCurrencies[total.accountId] ?? currencyCode
            if !total.expense.isZero {
                let value = convert(total.expense, from: sourceCode, missing: &missing)
                flows.spentTotal += value
                if let lineCategoryId = plannedAncestor(of: total.categoryId, planned: plannedCategoryIds, in: categoriesById) {
                    flows.spentByCategory[lineCategoryId, default: 0] += value
                } else {
                    flows.spentOther += value
                }
            }
            if !total.income.isZero {
                flows.income += convert(total.income, from: sourceCode, missing: &missing)
            }
        }
        return flows
    }

    /// `categoryId` itself when planned, else the nearest planned ancestor; nil for Everything else.
    func plannedAncestor(
        of categoryId: String?,
        planned: Set<String>,
        in categoriesById: [String: SpendingCategory]
    ) -> String? {
        var current = categoryId
        var visited: Set<String> = []
        while let id = current, visited.insert(id).inserted {
            if planned.contains(id) { return id }
            current = categoriesById[id]?.parentCategoryId
        }
        return nil
    }

    func convert(
        _ amount: Amount,
        from sourceCode: String,
        missing: inout Set<String>
    ) -> Decimal {
        if sourceCode != currencyCode, !sourceCode.isEmpty, !hasRate(sourceCode) || !hasRate(currencyCode) {
            missing.insert(hasRate(sourceCode) ? currencyCode : sourceCode)
        }
        return CurrencyConversion.convertExactly(amount, from: sourceCode, to: currencyCode, ratesByCode: ratesByCode)
    }

    func hasRate(_ code: String) -> Bool {
        (ratesByCode[code] ?? 0) > 0
    }

    /// Rounded to whole currency units (half away from zero).
    func whole(_ value: Decimal) -> Amount {
        Amount(value, fractionDigits: 0)
    }

    func timing() -> BudgetMonthSummary.Timing {
        guard let monthInterval = calendar.dateInterval(of: .month, for: month) else { return .past }
        if now >= monthInterval.end { return .past }
        if now < monthInterval.start { return .future }
        let daysInMonth = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        let day = calendar.component(.day, from: now)
        return .current(daysLeft: daysInMonth - day + 1, pace: Double(day) / Double(daysInMonth))
    }

    func perDay(
        left: Amount,
        timing: BudgetMonthSummary.Timing
    ) -> Amount? {
        guard case let .current(daysLeft, _) = timing, daysLeft > 0 else { return nil }
        guard left > .zero else { return .zero }
        return whole(left.decimal / Decimal(daysLeft))
    }

    func lineProgress(
        id: String,
        target: BudgetMonthSummary.LineProgress.Target,
        planned: Amount,
        spent: Amount,
        timing: BudgetMonthSummary.Timing
    ) -> BudgetMonthSummary.LineProgress {
        let state: BudgetMonthSummary.LineProgress.State
        if spent > planned {
            state = .over
        } else if spent < planned,
                  case let .current(_, pace) = timing,
                  spent.decimal >= planned.decimal * Constants.warningShare,
                  NSDecimalNumber(decimal: spent.decimal / planned.decimal).doubleValue > pace {
            state = .warning
        } else {
            state = .normal
        }
        return BudgetMonthSummary.LineProgress(id: id, target: target, planned: planned, spent: spent, state: state)
    }

    /// Highest share first; ties by planned amount, then id, so the order is stable.
    static func byUsage(
        _ lhs: BudgetMonthSummary.LineProgress,
        _ rhs: BudgetMonthSummary.LineProgress
    ) -> Bool {
        if lhs.fraction != rhs.fraction { return lhs.fraction > rhs.fraction }
        if lhs.planned != rhs.planned { return rhs.planned < lhs.planned }
        return lhs.id < rhs.id
    }
}
