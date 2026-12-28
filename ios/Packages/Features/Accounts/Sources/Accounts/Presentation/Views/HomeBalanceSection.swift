// TODO(KEEP-145): build it for Android with Home; SkipUI has no `Grid`.
#if !os(Android)
import AccountsApi
import Assets
import CoreUI
import SwiftUI

/// Home's Balance section (Penpot "Home"): net worth on the left, Assets and Liabilities on the right.
///
/// Tapping the card pushes Accounts. Nothing is drawn until the accounts load.
struct HomeBalanceSection: View {
    // MARK: - Constructors

    init(viewModel: AccountsBalanceCardViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - UI Structure

    var body: some View {
        content
            // Runs while the section is still empty: the zero-height placeholder keeps it on screen.
            .task {
                await viewModel.observe()
            }
    }

    @ViewBuilder private var content: some View {
        if let state = viewModel.state {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                SectionHeader(Strings.Accounts.homeBalance)
                card(state)
            }
            .padding(.top, Spacing.md)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(UITestIdentifiers.Home.balanceSection)
        } else {
            Color.clear
                .frame(height: 0)
        }
    }

    // MARK: - Private Variables

    @State private var viewModel: AccountsBalanceCardViewModel
    @Environment(\.actionHandler)
    private var actionHandler
}

// MARK: - Private Methods

private extension HomeBalanceSection {
    func card(_ state: HomeBalanceCardState) -> some View {
        Button {
            actionHandler.handle(AccountsActions.showAccounts)
        } label: {
            HStack(alignment: .center, spacing: Spacing.sm) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    AmountText(state.netWorth, kind: state.netWorthKind, style: .title)
                    Text(Strings.Accounts.homeNetWorthCaption)
                        .font(AppFonts.subheadline)
                        .foregroundStyle(AppColors.Text.secondary)
                }
                Spacer(minLength: Spacing.sm)
                Grid(alignment: .trailing, horizontalSpacing: Spacing.xs, verticalSpacing: Spacing.sm) {
                    detailRow(Strings.Accounts.assets, amount: state.assets, kind: .balance(isNegative: false))
                    detailRow(Strings.Accounts.liabilities, amount: state.liabilities, kind: state.liabilitiesKind)
                }
                .fixedSize()
            }
            .padding(Spacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardBackground()
            .contentShape(RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.accessibilityLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(UITestIdentifiers.Home.balanceCard)
    }

    func detailRow(
        _ label: String,
        amount: String,
        kind: MoneyKind
    ) -> some View {
        GridRow(alignment: .firstTextBaseline) {
            Text(label)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
            AmountText(amount, kind: kind)
                .fixedSize()
        }
    }
}
#endif
