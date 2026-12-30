import CoreDomain
import CoreUtilities
import Foundation

/// Formats a favorite's optional amount, using the account currency when it is known.
enum FavoriteAmountFormatter {
    static func format(_ amount: Amount, currencyCode: String?) -> String {
        if let currencyCode {
            return CurrencyFormatter.format(amount: amount.decimal, currencyCode: currencyCode)
        }
        return amount.plainString(fractionDigits: amount.rounded(toFractionDigits: 0) == amount ? 0 : 2)
    }
}
