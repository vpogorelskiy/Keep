import Assets
import CoreUI
import Icons
import SwiftUI

/// Expense/Income amount card: the account button on top, the amount below.
struct TransactionAmountCard: View {
    // MARK: - Constructors

    /// - Parameter onAmountTap: when set (split mode), tapping the amount calls it and the card keeps
    ///   its content height instead of filling the space above the keypad.
    init(
        amount: AccountAmount,
        onAccountTap: @escaping () -> Void,
        onAmountTap: (() -> Void)? = nil
    ) {
        self.amount = amount
        self.onAccountTap = onAccountTap
        self.onAmountTap = onAmountTap
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Spacing.sm) {
            AccountPill(
                row: amount.account,
                fill: AppColors.Background.sheet,
                accessibilityIdentifier: UITestIdentifiers.Transactions.accountRow,
                action: onAccountTap
            )
            if let onAmountTap {
                Button(action: onAmountTap) {
                    AmountValueView(value: amount.value, currency: amount.currency)
                        .padding(.vertical, Spacing.xs)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(UITestIdentifiers.Split.totalCard)
            } else {
                Spacer(minLength: 0)
                AmountValueView(value: amount.value, currency: amount.currency)
                    .accessibilityIdentifier(UITestIdentifiers.Transactions.fromAmount)
                Spacer(minLength: 0)
            }
        }
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, maxHeight: onAmountTap == nil ? .infinity : nil)
        .cardBackground(.raised)
    }

    // MARK: - Private Variables

    private let amount: AccountAmount
    private let onAccountTap: () -> Void
    private let onAmountTap: (() -> Void)?
}
