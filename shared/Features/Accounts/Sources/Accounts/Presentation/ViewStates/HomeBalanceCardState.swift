import Assets
import CoreUI
import CoreUtilities
import Foundation

/// What Home's Balance card shows (Penpot "Home").
///
/// Net worth, assets and liabilities in the default currency, already formatted without a sign (`AmountText`
/// adds it from the kind).
struct HomeBalanceCardState: Equatable {
    // MARK: - Public Variables

    let netWorth: String
    let netWorthKind: MoneyKind
    let assets: String
    let liabilities: String
    let liabilitiesKind: MoneyKind
    /// VoiceOver reads the card as one element: "Net worth $15,140.30, Assets …, Liabilities −$450.20".
    let accessibilityLabel: String

    // MARK: - Constructors

    init(
        summary: AccountsSummary,
        locale: Locale = .current
    ) {
        func format(_ amount: Decimal) -> String {
            CurrencyFormatter.format(amount: amount.magnitude, currencyCode: summary.currencyCode, locale: locale)
        }
        netWorth = format(summary.netWorth)
        netWorthKind = .balance(isNegative: summary.netWorth < 0)
        assets = format(summary.assets)
        liabilities = format(summary.liabilities)
        liabilitiesKind = .balance(isNegative: summary.liabilities < 0)
        accessibilityLabel = [
            Strings.Accounts.spokenFigure(Strings.Accounts.netWorth, MoneyFormatting.signedText(netWorth, kind: netWorthKind)),
            Strings.Accounts.spokenFigure(Strings.Accounts.assets, assets),
            Strings.Accounts.spokenFigure(Strings.Accounts.liabilities, MoneyFormatting.signedText(liabilities, kind: liabilitiesKind))
        ].joined(separator: Constants.accessibilitySeparator)
    }

    // MARK: - Constants

    private enum Constants {
        static let accessibilitySeparator = ", "
    }
}
