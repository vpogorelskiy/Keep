import Analytics
import Assets
import BudgetsApi
import CoreUI
import SwiftUI

/// The Budget tab: Spending, Income, Savings and By category for one month (Penpot "Budgets":
/// "Budget / …" boards). Without a plan it shows the month's results and a "Plan your month" card.
struct BudgetScreen: View {
    // MARK: - Constructors

    init(viewModel: BudgetViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                BudgetPeriodSwitcher(viewModel: viewModel.dateSwitcherViewModel)
                content
            }
            // Also while loading, when nothing in the stack is as wide as the screen.
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.xl)
        }
        .background(AppColors.Background.grouped)
        .navigationTitle(Strings.Budgets.title)
        .toolbar {
            if viewModel.hasPlan {
                ToolbarItem(placement: .topBarTrailing) {
                    editButton
                }
            }
        }
        .task {
            await viewModel.observe()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Budget.screen)
        .trackScreen(.budget)
    }

    @ViewBuilder private var content: some View {
        if let state = viewModel.state {
            VStack(spacing: Spacing.md) {
                section(Strings.Budgets.sectionSpending, trailing: nil) {
                    BudgetSummaryCard(card: state.spending)
                        .accessibilityIdentifier(UITestIdentifiers.Budget.spendingCard)
                }
                section(Strings.Budgets.sectionIncome, trailing: nil) {
                    BudgetSummaryCard(card: state.income)
                        .accessibilityIdentifier(UITestIdentifiers.Budget.incomeCard)
                }
                section(Strings.Budgets.sectionSavings, trailing: nil) {
                    BudgetSummaryCard(card: state.savings)
                        .accessibilityIdentifier(UITestIdentifiers.Budget.savingsCard)
                }
                if state.hasPlan {
                    section(Strings.Budgets.sectionByCategory, trailing: state.categoriesHeaderTrailing) {
                        linesCard(state.lines)
                    }
                } else {
                    planCard
                }
            }
        } else {
            ProgressView()
                .padding(.top, Spacing.xxl)
        }
    }

    private var editButton: some View {
        Button {
            actionHandler.handle(BudgetsActions.editPlan)
        } label: {
            Image(icon: Icons.Budgets.editPlan)
                .font(AppFonts.headline)
                .foregroundStyle(AppColors.Text.primary)
        }
        .accessibilityLabel(Strings.Budgets.editPlan)
        .accessibilityIdentifier(UITestIdentifiers.Budget.editPlanButton)
    }

    private var planCard: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                Image(icon: Icons.Budgets.planHero)
                    .font(AppFonts.title2)
                    .foregroundStyle(AppColors.accent)
                    .frame(width: Size.touchTarget, height: Size.touchTarget)
                    .background(AppColors.accentSoft, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(Strings.Budgets.planYourMonth)
                        .font(AppFonts.headline)
                        .foregroundStyle(AppColors.Text.primary)
                        .accessibilityAddTraits(.isHeader)
                    Text(Strings.Budgets.planYourMonthMessage)
                        .font(AppFonts.footnote)
                        .foregroundStyle(AppColors.Text.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            PrimaryActionButton(Strings.Budgets.createPlan) {
                actionHandler.handle(BudgetsActions.createPlan)
            }
            .accessibilityIdentifier(UITestIdentifiers.Budget.createPlanButton)
        }
        .padding(Spacing.md)
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Budget.planCard)
    }

    // MARK: - Private Variables

    @State private var viewModel: BudgetViewModel
    @Environment(\.actionHandler)
    private var actionHandler
}

// MARK: - Private Methods

private extension BudgetScreen {
    func section<Content: View>(
        _ title: String,
        trailing: String?,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            SectionHeader(title, trailing: trailing)
            content()
        }
    }

    func linesCard(_ lines: [BudgetTabViewState.LineRow]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.element.id) { index, line in
                BudgetLineRow(line: line, showsSeparator: index < lines.count - 1)
                    .accessibilityIdentifier(UITestIdentifiers.Budget.line(line.id))
            }
        }
        .cardBackground()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Budget.linesList)
    }
}

/// The month switcher (months only); observes its model so the title follows navigation.
struct BudgetPeriodSwitcher: View {
    // MARK: - UI Structure

    var body: some View {
        PeriodSwitcher(
            title: viewModel.formattedDate,
            previousLabel: Strings.Budgets.periodPrevious,
            nextLabel: Strings.Budgets.periodNext,
            identifiers: PeriodSwitcher.Identifiers(
                title: UITestIdentifiers.Budget.dateSwitcherTitle,
                previous: UITestIdentifiers.Budget.dateSwitcherPrevious,
                next: UITestIdentifiers.Budget.dateSwitcherNext
            ),
            onPrevious: { viewModel.navigateDate(direction: -1) },
            onNext: { viewModel.navigateDate(direction: 1) }
        )
        .frame(minWidth: Constants.minWidth)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(UITestIdentifiers.Budget.dateSwitcher)
    }

    // MARK: - Private Variables

    let viewModel: DateSwitcherViewModel

    // MARK: - Constants

    private enum Constants {
        static let minWidth: CGFloat = 220
    }
}
