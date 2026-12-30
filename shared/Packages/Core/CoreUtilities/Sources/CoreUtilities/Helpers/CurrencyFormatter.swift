#if os(Android)
import CoreDomain
#endif
import Foundation

/// Utility for formatting currency amounts.
public enum CurrencyFormatter {
    // MARK: - Public Methods

    /// Formats a decimal amount with currency code.
    public static func format(
        amount: Decimal,
        currencyCode: String,
        locale: Locale = .current
    ) -> String {
        let formatter = currencyFormatter(currencyCode: currencyCode, locale: locale)
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(amount) \(currencyCode)"
    }

    /// A short form for amounts from 1 000 up.
    ///
    /// In the locale's own words and with the currency where the locale puts it: "$55.6K", "55,6 тыс. ₽", "R$
    /// 1,2 mi". Smaller amounts are formatted in full, as `format` does ("$999.50").
    public static func formatCompact(
        amount: Decimal,
        currencyCode: String,
        locale: Locale = .current
    ) -> String {
        guard amount.magnitude >= Constants.compactThreshold else {
            return format(amount: amount, currencyCode: currencyCode, locale: locale)
        }
        return formatCompactNotation(amount: amount, currencyCode: currencyCode, locale: locale)
    }

    /// Compact notation for every amount, with at most one fraction digit: "$500", "$2.5K", "1,2 млн ₽".
    ///
    /// For chart axis labels, where "$500.00" would be noise.
    public static func formatCompactNotation(
        amount: Decimal,
        currencyCode: String,
        locale: Locale = .current
    ) -> String {
        if #available(iOS 18, macOS 15, *) {
            return systemCompactNotation(amount: amount, currencyCode: currencyCode, locale: locale)
        }
        return patternCompactNotation(amount: amount, currencyCode: currencyCode, locale: locale)
    }

    /// Foundation's compact currency notation (iOS 18+).
    @available(iOS 18, macOS 15, *)
    static func systemCompactNotation(
        amount: Decimal,
        currencyCode: String,
        locale: Locale
    ) -> String {
        amount.formatted(
            .currency(code: currencyCode)
                .notation(.compactName)
                .precision(.fractionLength(Constants.compactFractionDigits))
                .locale(locale)
        )
    }

    /// The iOS 17 form of `systemCompactNotation`.
    ///
    /// The compact number ("55,6 тыс.", iOS 16+) put in place of the digit in the locale's currency pattern
    /// for one ("1 ₽", "$1", "-$1"). Matches the iOS 18 output.
    static func patternCompactNotation(
        amount: Decimal,
        currencyCode: String,
        locale: Locale
    ) -> String {
        let number = amount.magnitude.formatted(
            .number
                .notation(.compactName)
                .precision(.fractionLength(Constants.compactFractionDigits))
                .locale(locale)
        )
        let formatter = currencyFormatter(currencyCode: currencyCode, locale: locale)
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        let one: Decimal = amount < 0 ? -1 : 1
        let digit = oneDigit(locale: locale)
        guard let pattern = formatter.string(from: one as NSDecimalNumber),
              let range = pattern.range(of: digit) else {
            return (amount < 0 ? Constants.minus : "") + number + " " + currencyCode
        }
        return pattern.replacingCharacters(in: range, with: number)
    }

    // MARK: - Constants

    private enum Constants {
        static let compactThreshold: Decimal = 1_000
        static let compactFractionDigits = 0...1
        static let minus = "-"
        static let one: NSNumber = 1
    }
}

// MARK: - Private Methods

private extension CurrencyFormatter {
    static func currencyFormatter(currencyCode: String, locale: Locale) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        formatter.locale = locale
        #if os(Android)
        // Foundation there shows 2 digits for HUF, Apple's shows none. An unknown currency keeps Foundation's 2.
        if !currencyCode.isEmpty {
            let digits = Amount.fractionDigits(currencyCode: currencyCode)
            formatter.minimumFractionDigits = digits
            formatter.maximumFractionDigits = digits
        }
        #endif
        return formatter
    }

    /// "1" in the locale's own digits ("١" in Arabic).
    static func oneDigit(locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        return formatter.string(from: Constants.one) ?? "1"
    }
}
