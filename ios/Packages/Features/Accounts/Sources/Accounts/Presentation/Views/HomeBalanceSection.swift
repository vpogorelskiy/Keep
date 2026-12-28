import AccountsApi
import Assets
import CoreUI
import SwiftUI

/// Home's Balance section (Penpot "Home"): net worth on the left, Assets and Liabilities on the right.
///
/// Tapping the card pushes Accounts. Nothing is drawn until the accounts load.
public struct HomeBalanceSection: View {
    // MARK: - Constructors

    public init(viewModel: AccountsBalanceCardViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    // MARK: - UI Structure

    public var body: some View {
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
        let assets = AmountText(state.assets, kind: .balance(isNegative: false))
        let liabilities = AmountText(state.liabilities, kind: state.liabilitiesKind)
        return Button {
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
                    detailRow(Strings.Accounts.assets, amount: assets, sameWidthAs: liabilities)
                    detailRow(Strings.Accounts.liabilities, amount: liabilities, sameWidthAs: assets)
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

    /// - Parameter otherAmount: the other row's amount, laid out invisibly: `Grid` has no columns on Android, so
    ///   equally wide amounts are what lines up the labels.
    func detailRow(
        _ label: String,
        amount: AmountText,
        sameWidthAs otherAmount: AmountText
    ) -> some View {
        GridRow(alignment: .firstTextBaseline) {
            Text(label)
                .font(AppFonts.footnote)
                .foregroundStyle(AppColors.Text.secondary)
            ZStack(alignment: .trailing) {
                otherAmount
                    .hidden()
                    // On Android `hidden()` alone leaves it to TalkBack.
                    .accessibilityHidden(true)
                amount
            }
            .fixedSize()
        }
    }
}
