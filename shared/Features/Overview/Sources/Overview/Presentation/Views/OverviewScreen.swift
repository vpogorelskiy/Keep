import Analytics
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import OverviewApi
import SwiftUI

/// Where the money went (donut) and how it moved over time (line chart) for one period.
///
/// Drill-down screens (a category's subcategories) always show the donut.
public struct OverviewScreen: View {
    // MARK: - Constructors

    /// - Parameter topCard: shown under the period switcher on the root Overview (the support card).
    public init(
        viewModel: OverviewViewModel,
        screenTitle: String?,
        topCard: AnyView? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        self.screenTitle = screenTitle
        self.topCard = topCard
    }

    // MARK: - UI Structure

    public var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                OverviewPeriodSwitcher(viewModel: viewModel.dateSwitcherViewModel)

                if let topCard {
                    topCard
                }

                if viewModel.isRootLevel && !viewModel.showsLineChart {
                    typeControl
                }

                content
            }
            // Also while loading, when nothing in the stack is as wide as the screen.
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.xl)
        }
        .background(AppColors.Background.grouped)
        .navigationTitle(screenTitle ?? Strings.Overview.title)
        .toolbar {
            if viewModel.isRootLevel {
                ToolbarItem(placement: .topBarTrailing) {
                    chartModeButton
                }
            }
        }
        .task {
            await viewModel.observe()
        }
        .trackScreen(.overview)
    }

    @ViewBuilder private var content: some View {
        if !viewModel.hasLoaded && viewModel.isLoading {
            ProgressView()
                .padding(.top, Spacing.xxl)
        } else if viewModel.showsLineChart {
            TrendsLineChart(
                trends: viewModel.trends,
                visibleLines: viewModel.visibleTrendLines,
                periodKind: viewModel.selectedPeriod.kind,
                currencyCode: viewModel.defaultCurrencyCode,
                accessibilitySummary: trendsAccessibilitySummary
            )
            trendsSection
        } else if viewModel.breakdown.rows.isEmpty {
            emptyState
        } else {
            CategoryDonutChart(
                items: donutItems,
                center: donutCenter,
                selectedSliceId: viewModel.selectedSliceId,
                onSelectSlice: selectSlice
            )
            categorySection
            if !viewModel.isRootLevel {
                showAllTransactionsButton
            }
        }
    }

    private var typeControl: some View {
        CapsuleSegmentedControl(
            selection: Binding(
                get: { viewModel.selectedType },
                set: { type in Task { await viewModel.selectType(type) } }
            ),
            segments: [
                .init(CategoryType.expense, title: Strings.Overview.typeExpense),
                .init(CategoryType.income, title: Strings.Overview.typeIncome)
            ]
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Overview.typePicker)
    }

    /// A selected slice's rows lead the list, drawn bigger.
    private var categorySection: some View {
        let rows = viewModel.displayedRows
        let highlightedIds = viewModel.highlightedRowIds
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(Strings.Overview.byCategory, trailing: Strings.Overview.categoryCount(rows.count))
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    categoryRow(
                        row,
                        isHighlighted: highlightedIds.contains(row.id),
                        showsSeparator: index < rows.count - 1
                    )
                }
            }
            .cardBackground()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Overview.list)
        }
    }

    /// Drill-down only: the parent's transactions together with all its subcategories'.
    private var showAllTransactionsButton: some View {
        Button {
            actionHandler.handle(
                OverviewActions.showCategoryTransactions(
                    categoryIds: viewModel.parentSubtreeCategoryIds,
                    title: screenTitle ?? Strings.Overview.title,
                    selectedPeriod: viewModel.selectedPeriod
                )
            )
        } label: {
            HStack {
                Text(Strings.Overview.showAllTransactions)
                    .font(AppFonts.body)
                    .foregroundStyle(AppColors.accent)
                Spacer(minLength: Spacing.xs)
                Image(icon: Icons.DesignSystem.chevronRight)
                    .font(AppFonts.footnoteEmphasized)
                    .foregroundStyle(AppColors.Text.tertiary)
            }
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: Constants.actionRowHeight)
            .cardBackground()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Overview.showAllTransactions)
    }

    private var trendsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(
                Strings.Overview.trends,
                trailing: viewModel.previousPeriodTitle.map(Strings.Overview.trendsComparison)
            )
            VStack(spacing: 0) {
                ForEach(Array(TrendLine.allCases.enumerated()), id: \.element) { index, line in
                    trendRow(line, showsSeparator: index < TrendLine.allCases.count - 1)
                }
            }
            .cardBackground()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Overview.trendsList)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Spacing.md) {
            Image(icon: Icons.Overview.tab)
                .scaledFont(size: Constants.emptyIconSize, relativeTo: .largeTitle)
                .foregroundStyle(AppColors.Text.tertiary)

            Text(viewModel.selectedType == .expense ? Strings.Overview.emptyTitle : Strings.Overview.emptyIncomeTitle)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)

            Text(viewModel.selectedType == .expense ? Strings.Overview.emptyMessage : Strings.Overview.emptyIncomeMessage)
                .font(AppFonts.subheadline)
                .foregroundStyle(AppColors.Text.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xxl)
        .padding(.horizontal, Spacing.lg)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(UITestIdentifiers.Overview.emptyState)
    }

    /// A plain button: the toolbar already draws the glass circle (same as the gear).
    private var chartModeButton: some View {
        let showsLine = viewModel.showsLineChart
        return Button {
            Task { await viewModel.toggleChartMode() }
        } label: {
            Image(icon: showsLine ? Icons.Overview.donutMode : Icons.Overview.lineChartMode, weight: .bold)
                .font(.body.weight(.semibold))
                .foregroundStyle(AppColors.Text.primary)
        }
        .accessibilityLabel(showsLine ? Strings.Overview.showDonutChart : Strings.Overview.showLineChart)
        .accessibilityIdentifier(UITestIdentifiers.Overview.chartModeToggle)
    }

    // MARK: - Private Variables

    @State private var viewModel: OverviewViewModel
    @Environment(\.actionHandler)
    private var actionHandler
    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    private let screenTitle: String?
    private let topCard: AnyView?

    // MARK: - Constants

    private enum Constants {
        static let emptyIconSize: CGFloat = 48
        static let percentScale: Double = 100
        static let actionRowHeight: CGFloat = 48
    }
}

// MARK: - Private Methods

private extension OverviewScreen {
    func categoryRow(
        _ row: CategoryBreakdown.Row,
        isHighlighted: Bool,
        showsSeparator: Bool
    ) -> some View {
        let spending = row.spending
        return Button {
            handleTap(on: spending)
        } label: {
            CategoryShareRow(
                iconId: spending.category.icon ?? Icons.Categories.default,
                title: spending.isParentOwn ? Strings.Overview.noSubcategory : spending.category.name,
                amount: formatted(row.spending.amount.magnitude.decimal),
                share: row.share,
                percentText: percentText(row.percent),
                color: OverviewChartColors.slice(colorIndex: row.colorIndex),
                showsSeparator: showsSeparator,
                isHighlighted: isHighlighted
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(
            spending.isParentOwn
                ? UITestIdentifiers.Overview.noSubcategoryRow
                : UITestIdentifiers.Overview.categoryRow(name: spending.category.name)
        )
    }

    /// The donut's slices with their VoiceOver names and values.
    var donutItems: [CategoryDonutChart.Item] {
        viewModel.breakdown.slices.map { slice in
            let name = viewModel.name(of: slice)
            return CategoryDonutChart.Item(
                slice: slice,
                name: name,
                accessibilityValue: Strings.Overview.sliceAccessibilityValue(
                    amount: formatted(slice.magnitude),
                    percent: percentText(slice.percent)
                ),
                accessibilityIdentifier: slice.kind == .other
                    ? UITestIdentifiers.Overview.donutSliceOther
                    : UITestIdentifiers.Overview.donutSlice(name: name)
            )
        }
    }

    /// The period total, or the selected slice's name, amount and share.
    var donutCenter: CategoryDonutChart.Center {
        guard let slice = viewModel.selectedSlice else {
            let total = viewModel.totalAmount.magnitude.decimal
            return .total(
                caption: Strings.Overview.donutTotal,
                amountText: formatted(total),
                compactAmountText: compactFormatted(total)
            )
        }
        return .selected(
            name: viewModel.name(of: slice),
            amountText: formatted(slice.magnitude),
            compactAmountText: compactFormatted(slice.magnitude),
            percentText: percentText(slice.percent)
        )
    }

    /// The slice grows and the rows reorder with an animation, unless Reduce Motion is on.
    func selectSlice(id: String) {
        withAnimation(reduceMotion ? nil : .snappy) {
            viewModel.selectSlice(id: id)
        }
    }

    func trendRow(_ line: TrendLine, showsSeparator: Bool) -> some View {
        let summary = viewModel.trends.summary(for: line)
        let amount = summary?.amount ?? 0
        return TrendRow(
            line: line,
            title: title(for: line),
            amountText: amountText(amount, line: line),
            amountColor: amountColor(amount, line: line),
            changeText: summary?.change.map(changeText),
            isOn: !viewModel.hiddenTrendLines.contains(line),
            showsSeparator: showsSeparator
        ) {
            viewModel.toggleTrendLine(line)
        }
    }

    /// What VoiceOver reads for the line chart: each visible line with its period amount.
    var trendsAccessibilitySummary: String {
        let items = viewModel.visibleTrendLines.map { line in
            Strings.Overview.trendAccessibilityValue(
                title: title(for: line),
                amount: amountText(viewModel.trends.summary(for: line)?.amount ?? 0, line: line)
            )
        }
        return items.formatted(.list(type: .and).locale(.app))
    }

    func formatted(_ magnitude: Decimal) -> String {
        CurrencyFormatter.format(amount: magnitude, currencyCode: viewModel.defaultCurrencyCode)
    }

    func compactFormatted(_ magnitude: Decimal) -> String {
        CurrencyFormatter.formatCompact(amount: magnitude, currencyCode: viewModel.defaultCurrencyCode)
    }

    func percentText(_ percent: Int) -> String {
        (Double(percent) / Constants.percentScale).formatted(.percent.precision(.fractionLength(0)).locale(.app))
    }

    func changeText(_ change: Double) -> String {
        change.formatted(
            .percent.precision(.fractionLength(1)).sign(strategy: .always(includingZero: false)).locale(.app)
        )
    }

    func title(for line: TrendLine) -> String {
        switch line {
        case .income: Strings.Overview.trendIncome
        case .expense: Strings.Overview.trendExpense
        case .cashFlow: Strings.Overview.trendCashFlow
        case .balance: Strings.Overview.trendBalance
        }
    }

    /// Income "+", expense "−", cash flow signed, balance "−" only below zero.
    func amountText(_ amount: Decimal, line: TrendLine) -> String {
        let magnitude = formatted(abs(amount))
        switch line {
        case .income:
            return MoneyFormatting.signedText(magnitude, kind: .income)
        case .expense:
            return MoneyFormatting.signedText(magnitude, kind: .expense)
        case .cashFlow:
            if amount > 0 { return MoneyFormatting.plusSign + magnitude }
            if amount < 0 { return MoneyFormatting.minusSign + magnitude }
            return magnitude
        case .balance:
            return MoneyFormatting.signedText(magnitude, kind: .balance(isNegative: amount < 0))
        }
    }

    func amountColor(_ amount: Decimal, line: TrendLine) -> Color {
        switch line {
        case .income: MoneyFormatting.color(for: .income)
        case .expense: MoneyFormatting.color(for: .expense)
        case .cashFlow: AppColors.Text.primary
        case .balance: MoneyFormatting.color(for: .balance(isNegative: amount < 0))
        }
    }

    /// The "No subcategory" row and categories without subcategory spending open their
    /// transactions; the others drill down.
    func handleTap(on spending: CategorySpending) {
        let category = spending.category
        if spending.isParentOwn {
            actionHandler.handle(
                OverviewActions.showCategoryTransactions(
                    categoryIds: [category.id],
                    title: Strings.Overview.noSubcategoryTitle(category.name),
                    selectedPeriod: viewModel.selectedPeriod
                )
            )
        } else {
            actionHandler.handle(
                OverviewActions.tapCategory(
                    category: category,
                    hasChildren: viewModel.drillsDown(into: category),
                    selectedPeriod: viewModel.selectedPeriod
                )
            )
        }
    }
}

/// The Week / Month / Year / Custom / All time switcher; observes the switcher model so the title
/// follows navigation.
struct OverviewPeriodSwitcher: View {
    // MARK: - UI Structure

    var body: some View {
        PeriodSwitcherControl(
            viewModel: viewModel,
            previousLabel: Strings.Overview.periodPrevious,
            nextLabel: Strings.Overview.periodNext,
            identifiers: PeriodSwitcher.Identifiers(
                title: UITestIdentifiers.Overview.dateSwitcherTitle,
                previous: UITestIdentifiers.Overview.dateSwitcherPrevious,
                next: UITestIdentifiers.Overview.dateSwitcherNext
            ),
            minWidth: Constants.minWidth
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Overview.dateSwitcher)
    }

    // MARK: - Private Variables

    let viewModel: DateSwitcherViewModel

    // MARK: - Constants

    private enum Constants {
        static let minWidth: CGFloat = 220
    }
}
