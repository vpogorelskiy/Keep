import Assets
import CoreUI
import SwiftUI

/// One side (From or To) of a transfer. Only the focused card takes keypad input; it has the raised
/// surface and a primary-colored amount, the other is flat with a greyed amount of the same size.
/// Tapping the card outside its account button moves focus to it; the account button only opens the
/// account picker.
struct TransferAmountCard: View {
    // MARK: - Constructors

    init(
        amount: AccountAmount,
        section: AmountSection,
        isFocused: Bool,
        footnote: String?,
        onFocus: @escaping () -> Void,
        onAccountTap: @escaping () -> Void
    ) {
        self.amount = amount
        self.section = section
        self.isFocused = isFocused
        self.footnote = footnote
        self.onFocus = onFocus
        self.onAccountTap = onAccountTap
    }

    // MARK: - UI Structure

    var body: some View {
        VStack(spacing: Spacing.xs) {
            AccountPill(
                row: amount.account,
                fill: isFocused ? AppColors.Background.sheet : AppColors.Background.surfaceRaised,
                accessibilityIdentifier: section == .from
                    ? UITestIdentifiers.Transactions.accountRow
                    : UITestIdentifiers.Transactions.toAccountRow,
                action: onAccountTap
            )
            Spacer(minLength: 0)
            amountButton
            if let footnote {
                Text(footnote)
                    .font(AppFonts.footnote)
                    .foregroundStyle(AppColors.Text.secondary)
                    .accessibilityIdentifier(UITestIdentifiers.Transactions.exchangeRate)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            isFocused ? AppColors.Background.surfaceRaised : Color.clear,
            in: RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: CornerRadius.card, style: .continuous))
        .onTapGesture(perform: onFocus)
        .animation(.snappy, value: isFocused)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(section == .from ? UITestIdentifiers.Transactions.fromCard : UITestIdentifiers.Transactions.toCard)
    }

    /// The amount as its own accessibility element: selected when focused, otherwise a button that
    /// moves focus here.
    private var amountButton: some View {
        AmountValueView(value: amount.value, currency: amount.currency, isActive: isFocused, isCompact: true)
            .accessibilityAddTraits(isFocused ? .isSelected : .isButton)
            .accessibilityHint(isFocused ? "" : Strings.Transactions.formEditAmountHint)
            .accessibilityAction { onFocus() }
            .accessibilityIdentifier(
                section == .from ? UITestIdentifiers.Transactions.fromAmount : UITestIdentifiers.Transactions.toAmount
            )
    }

    // MARK: - Private Variables

    private let amount: AccountAmount
    private let section: AmountSection
    private let isFocused: Bool
    private let footnote: String?
    private let onFocus: () -> Void
    private let onAccountTap: () -> Void
}
