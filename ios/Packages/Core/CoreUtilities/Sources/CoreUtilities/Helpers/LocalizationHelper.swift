import Foundation

/// Helper utilities for localization and internationalization.
public enum LocalizationHelper {
    /// Current app language code.
    public static var currentLanguage: String {
        Locale.current.language.languageCode?.identifier ?? "en"
    }

    /// Checks if current language is RTL.
    public static var isRTL: Bool {
        Locale.characterDirection(forLanguage: currentLanguage) == .rightToLeft
    }

    /// Formats currency with locale awareness.
    public static func formatCurrency(_ amount: Decimal, currencyCode: String) -> String {
        CurrencyFormatter.format(amount: amount, currencyCode: currencyCode)
    }

    /// Formats number with locale awareness.
    public static func formatNumber(_ number: Double, style: NumberFormatter.Style = .decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = style
        formatter.locale = Locale.current
        return formatter.string(from: number as NSNumber) ?? "\(number)"
    }
}
