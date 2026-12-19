import Assets
import BudgetsApi
import CoreUI
import SwiftUI

/// Home's This month section (Penpot "Home"): the header with the month name and a card that
/// switches to the Budget tab. Without a plan a "Plan your month" link under the figures opens the
/// plan editor. Nothing is drawn until the first load finishes (no loading placeholders).
struct HomeMonthSection: View {
    // MARK: - Constructors

    init(viewModel: BudgetMonthCardViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        content
            // Runs while the section is still empty: the zero-height placeholder keeps it on screen.
            .task {
                viewModel.start()
            }
    }

    @ViewBuilder private var content: some View {
        if let state = viewModel.state {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionHeader(Strings.Budgets.thisMonth, trailing: state.monthName)
                card(state)
            }
            .padding(.top, Spacing.md)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Home.monthSection)
        } else {
            Color.clear
                .frame(height: 0)
        }
    }

    // MARK: - Private Variables

    @StateObject private var viewModel: BudgetMonthCardViewModel
    @Environment(\.actionHandler)
    private var actionHandler
}

// MARK: - Private Methods

private extension HomeMonthSection {
    func card(_ state: HomeMonthCardState) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                actionHandler.handle(BudgetsActions.openBudget)
            } label: {
                BudgetSummaryCardContent(card: state.card)
                    .padding(.horizontal, Spacing.md)
                    .padding(.top, Spacing.md)
                    .padding(.bottom, state.showsPlanLink ? Spacing.xxs : Spacing.md)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(state.card.accessibilityLabel)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier(UITestIdentifiers.Home.monthCard)
            if state.showsPlanLink {
                planLink
            }
        }
        .cardBackground()
    }

    var planLink: some View {
        Button {
            actionHandler.handle(BudgetsActions.createPlan)
        } label: {
            HStack(spacing: Spacing.xxs) {
                Text(Strings.Budgets.planYourMonth)
                Image(systemName: Icons.Budgets.planLinkChevron)
                    .font(AppFonts.footnoteEmphasized)
                    .accessibilityHidden(true)
            }
            .font(AppFonts.subheadline)
            .foregroundStyle(AppColors.accent)
            .frame(maxWidth: .infinity, minHeight: Size.touchTarget, alignment: .leading)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.xxs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(UITestIdentifiers.Home.planYourMonthButton)
    }
}
