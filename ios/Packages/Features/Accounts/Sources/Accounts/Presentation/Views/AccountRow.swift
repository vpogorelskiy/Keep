import AccountsApi
import Assets
import CoreDomain
import CoreUI
import CoreUtilities
import SwiftUI

/// An account in the accounts list.
///
/// Icon, name (followed by an accent star on the default account), "Type · Currency" and the balance, which
/// uses the negative color only below zero.
struct AccountRow: View {
    // MARK: - Public Variables

    let account: Account
    var isDefault: Bool = false
    var showsSeparator: Bool = false

    // MARK: - UI Structure

    var body: some View {
        MoneyRow(
            iconId: iconName,
            title: account.name,
            titleGlyph: isDefault ? defaultGlyph : nil,
            subtitle: Strings.Accounts.rowSubtitle(
                typeName: account.type.displayName,
                currencyCode: account.currencyCode
            ),
            trailing: .amount(CurrencyFormatter.format(
                amount: account.totalBalance.magnitude.decimal,
                currencyCode: account.currencyCode
            )),
            kind: .balance(isNegative: account.totalBalance < .zero),
            showsSeparator: showsSeparator
        )
    }
}

// MARK: - Private Methods

private extension AccountRow {
    var iconName: String {
        account.icon ?? account.type.iconId
    }

    /// The default account's star, read by VoiceOver as "Default account".
    var defaultGlyph: MoneyRow.Glyph {
        MoneyRow.Glyph(
            icon: Icons.Accounts.defaultIndicator,
            accessibilityLabel: Strings.Accounts.formDefaultAccount,
            tint: AppColors.accent
        )
    }
}

#if !os(Android)
#Preview {
    VStack(spacing: 0) {
        AccountRow(
            account: Account(
                name: "Main Wallet",
                type: .cash,
                currencyCode: "USD",
                initialBalance: 1000,
                transactionsBalance: 250
            ),
            isDefault: true,
            showsSeparator: true
        )

        AccountRow(account: Account(
            name: "Credit Card",
            type: .creditCard,
            currencyCode: "USD",
            initialBalance: 0,
            transactionsBalance: -450.20
        ))
    }
    .cardBackground()
    .padding()
    .background(AppColors.Background.grouped)
}
#endif
