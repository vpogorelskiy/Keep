import CoreDomain
import Foundation

/// Budget amounts in whole currency units ("$1,200", "−$200"), as the Budget tab and editor show them.
enum BudgetMoneyFormatter {
    // MARK: - Public Methods

    static func format(
        _ amount: Amount,
        currencyCode: String,
        locale: Locale = .current
    ) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = locale
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        // The typographic minus, where the locale's pattern places its sign.
        formatter.minusSign = Constants.minusSign
        let whole = Amount(amount.decimal, fractionDigits: 0)
        return formatter.string(from: whole.decimal as NSDecimalNumber) ?? "\(whole.plainString(fractionDigits: 0)) \(currencyCode)"
    }

    // MARK: - Constants

    private enum Constants {
        static let minusSign = "\u{2212}"
    }
}
