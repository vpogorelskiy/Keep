import CoreDomain
import Foundation

/// Amounts as the keypad edits them ("250", "4.5").
enum AmountText {
    /// Rounded to the currency's precision and without trailing zeros, so new digits append where the
    /// user expects them. An empty `currencyCode` (accounts not loaded yet) keeps the stored precision.
    static func input(
        _ amount: Amount,
        currencyCode: String
    ) -> String {
        amount.magnitude.rounded(toCurrency: currencyCode).plainString()
    }

    /// Tidies typed text the keypad leaves: drops a dangling separator and rounds input past the
    /// currency's precision, without padding with zeros the user didn't type.
    static func tidied(
        _ text: String,
        currencyCode: String
    ) -> String {
        var result = text
        if result.hasSuffix(".") { result.removeLast() }
        guard let separator = result.firstIndex(of: "."),
              result[result.index(after: separator)...].count > Amount.fractionDigits(currencyCode: currencyCode),
              let value = TransactionValidation.parsedAmount(result, currencyCode: currencyCode) else { return result }
        return input(value, currencyCode: currencyCode)
    }

    /// A spoken "4.50" reads back as 4.50, not 4.5.
    static func withCents(_ text: String) -> String {
        guard let separator = text.firstIndex(of: "."),
              text[text.index(after: separator)...].count == 1 else { return text }
        return text + "0"
    }
}
