import Assets
import BudgetsApi
import CoreDomain
import Foundation

/// Formats a `BudgetMonthSummary` for the Budget tab. Pure, so the texts are unit-tested.
struct BudgetTabViewStateBuilder {
    // MARK: - Public Variables

    let summary: BudgetMonthSummary
    /// The previous month, for the comparisons shown without a plan.
    let previous: BudgetMonthSummary?
    /// "November" (standalone month name of `summary`'s month).
    let monthName: String
    /// "October".
    let previousMonthName: String
    let money: (Amount) -> String

    // MARK: - Public Methods

    func build() -> BudgetTabViewState {
        guard let plan = summary.plan else { return withoutPlan() }
        let counts = [
            countText(plan.lines.filter { $0.state == .over }.count, Strings.Budgets.overCount),
            countText(plan.lines.filter { $0.state == .warning }.count, Strings.Budgets.closeCount)
        ].compactMap { $0 }
        return BudgetTabViewState(
            hasPlan: true,
            spending: spendingCard(plan),
            income: incomeCard(expected: plan.expectedIncome),
            savings: savingsCard(plan),
            categoriesHeaderTrailing: counts.isEmpty ? nil : ListFormatter.localizedString(byJoining: counts),
            lines: plan.lines.map(lineRow)
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let detailSeparator = " · "
        static let accessibilitySeparator = ", "
    }
}

// MARK: - Private Methods

private extension BudgetTabViewStateBuilder {
    var pace: Double? {
        if case let .current(_, pace) = summary.timing { return pace }
        return nil
    }

    var isPast: Bool { summary.timing == .past }

    var isCurrent: Bool {
        if case .current = summary.timing { return true }
        return false
    }

    /// The month's results, each compared with the previous month (its name under the figure).
    func withoutPlan() -> BudgetTabViewState {
        let saved = summary.actualSavings
        return BudgetTabViewState(
            hasPlan: false,
            spending: card(
                .large,
                value: money(summary.spent),
                caption: isCurrent ? Strings.Budgets.spentSoFar : Strings.Budgets.spent,
                previousValue: previous.map { money($0.spent) }
            ),
            income: card(
                .compact,
                value: money(summary.incomeReceived),
                valueStyle: .income,
                caption: isCurrent ? Strings.Budgets.receivedSoFarCaption : Strings.Budgets.receivedCaption,
                previousValue: previous.map { money($0.incomeReceived) }
            ),
            savings: card(
                .medium,
                value: money(saved),
                valueStyle: savingsStyle(saved: saved, planned: nil),
                caption: savingsCaption(saved: saved),
                previousValue: previous.map { money($0.actualSavings) }
            ),
            categoriesHeaderTrailing: nil,
            lines: []
        )
    }

    /// A card without a plan: the reference is the previous month, captioned with its name.
    func card(
        _ size: BudgetTabViewState.CardSize,
        value: String,
        valueStyle: BudgetTabViewState.Style = .primary,
        caption: String,
        previousValue: String?
    ) -> BudgetTabViewState.SummaryCard {
        let reference = previousValue.map { BudgetTabViewState.Reference(value: $0, caption: previousMonthName) }
        return BudgetTabViewState.SummaryCard(
            size: size,
            value: value,
            valueStyle: valueStyle,
            caption: caption,
            reference: reference,
            bar: nil,
            footer: nil,
            accessibilityLabel: spokenLabel(value: value, caption: caption, reference: reference, footer: nil)
        )
    }

    /// Spent against the plan. Footer: over the plan, else what's left (current and future months) or
    /// how far below the plan the month ended (nothing when exactly on it); the current month adds
    /// the days left and the daily amount.
    func spendingCard(_ plan: BudgetMonthSummary.Plan) -> BudgetTabViewState.SummaryCard {
        let difference = plan.plannedSpending - summary.spent
        let isOver = difference < .zero
        var footerText: String?
        if isOver {
            footerText = Strings.Budgets.overPlan(money(difference.magnitude))
        } else if !isPast {
            footerText = Strings.Budgets.lineLeft(money(difference))
        } else if !difference.isZero {
            footerText = Strings.Budgets.belowPlan(money(difference))
        }
        var details: [String] = []
        if case let .current(daysLeft, _) = summary.timing, let perDay = plan.perDay, !isOver {
            details = [Strings.Budgets.daysLeft(daysLeft), Strings.Budgets.perDay(money(perDay))]
        }
        let reference = BudgetTabViewState.Reference(value: money(plan.plannedSpending), caption: Strings.Budgets.planCaption)
        let footer = footerText.map { text in
            BudgetTabViewState.Footer(
                text: text,
                style: isOver ? .negative : .primary,
                detail: details.isEmpty ? nil : details.joined(separator: Constants.detailSeparator)
            )
        }
        return BudgetTabViewState.SummaryCard(
            size: .large,
            value: money(summary.spent),
            valueStyle: .primary,
            caption: Strings.Budgets.spent,
            reference: reference,
            bar: spendingBar(plan),
            footer: footer,
            accessibilityLabel: spokenLabel(value: money(summary.spent), caption: Strings.Budgets.spent, reference: reference, footer: footer, details: details)
        )
    }

    func spendingBar(_ plan: BudgetMonthSummary.Plan) -> BudgetTabViewState.Bar {
        BudgetTabViewState.Bar.spending(spent: summary.spent, planned: plan.plannedSpending, pace: pace)
    }

    /// Received against the expected income; without an income line only the received amount.
    func incomeCard(expected: Amount?) -> BudgetTabViewState.SummaryCard {
        let received = summary.incomeReceived
        let reference = expected.map { BudgetTabViewState.Reference(value: money($0), caption: Strings.Budgets.expectedCaption) }
        return BudgetTabViewState.SummaryCard(
            size: .compact,
            value: money(received),
            valueStyle: .income,
            caption: Strings.Budgets.receivedCaption,
            reference: reference,
            bar: expected.map { BudgetTabViewState.Bar(fraction: ratio(received, $0), style: .income, pace: pace) },
            footer: nil,
            accessibilityLabel: spokenLabel(value: money(received), caption: Strings.Budgets.receivedCaption, reference: reference, footer: nil)
        )
    }

    /// Saved (received − spent) against the planned savings. Past months: green at or above the plan,
    /// warning below it, negative under zero, with the difference as the footer. The current month
    /// stays neutral: income arrives on fixed dates, so being below the plan mid-month is normal.
    func savingsCard(_ plan: BudgetMonthSummary.Plan) -> BudgetTabViewState.SummaryCard {
        let saved = summary.actualSavings
        let planned = plan.plannedSavings
        let style = savingsStyle(saved: saved, planned: planned)
        var footerText: String?
        if isPast, let planned, saved != planned {
            footerText = saved < planned
                ? Strings.Budgets.belowPlan(money((planned - saved).magnitude))
                : Strings.Budgets.abovePlan(money(saved - planned))
        }
        let reference = planned.map { BudgetTabViewState.Reference(value: money($0), caption: Strings.Budgets.planCaption) }
        let footer = footerText.map { BudgetTabViewState.Footer(text: $0, style: style, detail: nil) }
        let caption = savingsCaption(saved: saved)
        return BudgetTabViewState.SummaryCard(
            size: .medium,
            value: money(saved),
            valueStyle: style,
            caption: caption,
            reference: reference,
            bar: planned.flatMap { savingsBar(saved: saved, planned: $0, style: style) },
            footer: footer,
            accessibilityLabel: spokenLabel(value: money(saved), caption: caption, reference: reference, footer: footer)
        )
    }

    func savingsStyle(
        saved: Amount,
        planned: Amount?
    ) -> BudgetTabViewState.Style {
        guard isPast else { return .primary }
        if saved < .zero { return .negative }
        if let planned, saved < planned { return .warning }
        return .income
    }

    func savingsCaption(saved: Amount) -> String {
        if saved < .zero { return Strings.Budgets.overspentSavings }
        return isCurrent ? Strings.Budgets.savedSoFar : Strings.Budgets.saved
    }

    /// Progress to the planned savings.
    ///
    /// Past it, full with a notch at the plan; below zero, the scale is the shortfall plus the plan, filled
    /// up to the zero dot. No bar for a plan that saves nothing.
    func savingsBar(
        saved: Amount,
        planned: Amount,
        style: BudgetTabViewState.Style
    ) -> BudgetTabViewState.Bar? {
        guard planned > .zero else { return nil }
        let fill: BudgetTabViewState.Style = style == .primary ? .accent : style
        if saved < .zero {
            let shortfall = saved.magnitude
            let zeroAt = shortfall.doubleValue / (shortfall + planned).doubleValue
            return BudgetTabViewState.Bar(fraction: zeroAt, style: fill, pace: nil, marker: .zeroDot(zeroAt))
        }
        let marker: BudgetTabViewState.Bar.Marker = saved > planned ? .planNotch(planned.doubleValue / saved.doubleValue) : .none
        return BudgetTabViewState.Bar(fraction: ratio(saved, planned), style: fill, pace: nil, marker: marker)
    }

    /// The VoiceOver label of a card: each figure with its caption, then the footer and its details
    /// (spoken separately, without the visual "·").
    func spokenLabel(
        value: String,
        caption: String,
        reference: BudgetTabViewState.Reference?,
        footer: BudgetTabViewState.Footer?,
        details: [String] = []
    ) -> String {
        let parts = [Strings.Budgets.spokenFigure(value, caption)]
            + [reference.map { Strings.Budgets.spokenFigure($0.value, $0.caption) }, footer?.text].compactMap { $0 }
            + details
        return parts.joined(separator: Constants.accessibilitySeparator)
    }

    func lineRow(_ line: BudgetMonthSummary.LineProgress) -> BudgetTabViewState.LineRow {
        let title: String
        let iconId: String?
        switch line.target {
        case let .category(category):
            title = category.name
            iconId = category.icon ?? Icons.Categories.default
        case .everythingElse:
            title = Strings.Budgets.everythingElse
            iconId = nil
        }
        let style: BudgetTabViewState.Style
        switch line.state {
        case .normal: style = .accent
        case .warning: style = .warning
        case .over: style = .negative
        }
        let isOver = line.remaining < .zero
        let status = isOver
            ? Strings.Budgets.lineOver(money(line.remaining.magnitude))
            : Strings.Budgets.lineLeft(money(line.remaining))
        var accessibilityValue = [Strings.BudgetEditor.lineAccessibilityValue(money(line.spent), money(line.planned)), status]
        if line.state == .warning {
            accessibilityValue.append(Strings.Budgets.aheadOfPace)
        }
        return BudgetTabViewState.LineRow(
            id: line.id,
            title: title,
            iconId: iconId,
            value: money(line.remaining.magnitude),
            statusWord: isOver ? Strings.Budgets.overWord : Strings.Budgets.leftWord,
            statusStyle: line.state == .normal ? .primary : style,
            bar: BudgetTabViewState.Bar(fraction: line.fraction, style: style, pace: pace),
            caption: Strings.Budgets.amountOfAmount(money(line.spent), money(line.planned)),
            accessibilityValue: accessibilityValue.joined(separator: Constants.accessibilitySeparator)
        )
    }

    func countText(
        _ count: Int,
        _ text: (Int) -> String
    ) -> String? {
        count > 0 ? text(count) : nil
    }

    func ratio(
        _ part: Amount,
        _ whole: Amount
    ) -> Double {
        guard whole > .zero else { return part > .zero ? 1 : 0 }
        return part.doubleValue / whole.doubleValue
    }
}
