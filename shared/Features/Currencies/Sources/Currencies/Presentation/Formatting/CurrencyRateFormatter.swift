import Assets
import CoreUtilities
import CurrenciesApi
import Foundation

/// Formats rates the way people read them.
///
/// "1 EUR = 117.18 RSD" (units of the default currency per one unit of the currency), the inverse of the
/// stored `Currency.exchangeRate`.
struct CurrencyRateFormatter {
    // MARK: - Constructors

    init(locale: Locale = .app) {
        self.locale = locale
    }

    // MARK: - Public Methods

    /// Units of the default currency per one unit of `currency`, or nil without a rate.
    static func basePerUnit(_ currency: Currency) -> Double? {
        currency.hasRate ? 1 / currency.exchangeRate : nil
    }

    /// "117.18", "1.0842", "0.00853": two decimals from 100, four below, three significant digits under 1.
    func format(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        if value >= Constants.largeValue {
            formatter.minimumFractionDigits = Constants.largeFractionDigits
            formatter.maximumFractionDigits = Constants.largeFractionDigits
        } else if value >= 1 {
            formatter.minimumFractionDigits = Constants.largeFractionDigits
            formatter.maximumFractionDigits = Constants.mediumFractionDigits
        } else {
            formatter.usesSignificantDigits = true
            formatter.maximumSignificantDigits = Constants.smallSignificantDigits
        }
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    /// "1 EUR = 117.18 RSD", or nil when `basePerUnit` is nil.
    func rateLine(
        currencyId: String,
        baseId: String,
        basePerUnit: Double?
    ) -> String? {
        guard let basePerUnit, basePerUnit > 0 else { return nil }
        return Strings.Currencies.rateLine(currencyId: currencyId, amount: format(basePerUnit), baseId: baseId)
    }

    /// Parses user input in the current locale ("117,5" or "117.5"); nil when not a positive number.
    func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        let value = formatter.number(from: trimmed)?.doubleValue
            ?? Double(trimmed.replacingOccurrences(of: ",", with: "."))
        guard let value, value > 0, value.isFinite else { return nil }
        return value
    }

    /// Text for an editable rate field: six significant digits, so tiny rates keep their precision;
    /// no grouping.
    func editableText(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.usesSignificantDigits = true
        formatter.maximumSignificantDigits = Constants.editableSignificantDigits
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    // MARK: - Private Variables

    private let locale: Locale

    // MARK: - Constants

    private enum Constants {
        static let largeValue: Double = 100
        static let largeFractionDigits = 2
        static let mediumFractionDigits = 4
        static let smallSignificantDigits = 3
        static let editableSignificantDigits = 6
    }
}
