import Foundation

/// User-selectable date display format, applied wherever the app shows a date to the user.
///
/// Data formats (CSV import/export) are not affected — they always use `yyyy-MM-dd`.
public enum AppDateFormat: String, CaseIterable, Identifiable, Sendable {
    /// Follows the device region with the full month name (long date style,
    /// e.g. "October 30, 2026" / "30 октября 2026 г.").
    case systemFull
    /// Follows the device region with an abbreviated month (medium date style,
    /// e.g. "Oct 30, 2026" / "30.10.2026"). Keeps the original `system` raw value, so a
    /// previously stored "system" choice maps here.
    case systemShort = "system"
    /// "Oct 30, 2026".
    case monthDayText
    /// "30.10.2026".
    case dayMonthNumeric
    /// "10/30/2026".
    case monthDayNumeric
    /// "2026-10-30".
    case iso

    /// How a single day is shown for a format.
    enum DayStyle: Equatable {
        /// The locale's own date style.
        case localized(DateFormatter.Style)
        /// A fixed pattern, e.g. "dd.MM.yyyy".
        case pattern(String)
    }

    /// How a month of a year is shown for a format.
    enum MonthStyle: Equatable {
        /// A fixed pattern, e.g. "MM.yyyy".
        case pattern(String)
        /// The localized month name with the year, e.g. "October 2026".
        case monthName
        /// Numeric when the locale's medium date style is numeric, otherwise `.monthName`.
        case localeDerived
    }

    public var id: String { rawValue }

    var dayStyle: DayStyle {
        switch self {
        case .systemFull:      return .localized(.long)
        case .systemShort:     return .localized(.medium)
        case .monthDayText:    return .pattern("MMM d, yyyy")
        case .dayMonthNumeric: return .pattern("dd.MM.yyyy")
        case .monthDayNumeric: return .pattern("MM/dd/yyyy")
        case .iso:             return .pattern("yyyy-MM-dd")
        }
    }

    var monthStyle: MonthStyle {
        switch self {
        case .systemShort:               return .localeDerived
        case .systemFull, .monthDayText: return .monthName
        case .dayMonthNumeric:           return .pattern("MM.yyyy")
        case .monthDayNumeric:           return .pattern("MM/yyyy")
        case .iso:                       return .pattern("yyyy-MM")
        }
    }

    /// Whether the format follows the device region, including its calendar and digits.
    var followsLocale: Bool {
        switch self {
        case .systemFull, .systemShort:                               return true
        case .monthDayText, .dayMonthNumeric, .monthDayNumeric, .iso: return false
        }
    }

    /// Whether the format is purely numeric, so it renders with Western digits regardless of the locale.
    var isNumeric: Bool {
        switch self {
        case .systemFull, .systemShort, .monthDayText: return false
        case .dayMonthNumeric, .monthDayNumeric, .iso: return true
        }
    }
}
