import Assets
import CoreUtilities
import Foundation

/// Formatting functions for the `DateSwitcher` title. Years are always shown as plain numbers, and
/// ranges of days (a week, a custom range, all time) as two days in the `day` format.
///
/// The feature that owns the switcher passes the app's date format setting in as closures, so the
/// switcher doesn't depend on where the setting lives. The closures are called for every title, so
/// observation tracks them: the title follows a format change without its own subscription.
public struct DatePeriodFormatter {
    // MARK: - Public Variables

    public let day: (Date) -> String
    public let month: (_ month: Int, _ year: Int) -> String

    // MARK: - Constructors

    public init(
        day: @escaping (Date) -> String,
        month: @escaping (_ month: Int, _ year: Int) -> String
    ) {
        self.day = day
        self.month = month
    }

    // MARK: - Public Methods

    /// The days from `start` to `end`, e.g. "01.01.2022 – 06.11.2026"; a single day when both fall
    /// on the same day of `calendar`.
    public func range(
        from start: Date,
        to end: Date,
        calendar: Calendar
    ) -> String {
        calendar.isDate(start, inSameDayAs: end)
            ? day(start)
            : Strings.Common.periodRange(from: day(start), to: day(end))
    }

    /// The VoiceOver reading of `range(from:to:calendar:)`: "from X to Y", or the single day.
    public func rangeAccessibilityLabel(
        from start: Date,
        to end: Date,
        calendar: Calendar
    ) -> String {
        calendar.isDate(start, inSameDayAs: end)
            ? day(start)
            : Strings.Common.periodRangeAccessibility(from: day(start), to: day(end))
    }
}

public extension DatePeriodFormatter {
    /// Locale-driven formatting, used by previews and when no app setting is provided.
    static let standard = DatePeriodFormatter(
        day: { $0.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(.app)) },
        month: { month, year in
            let date = Calendar.current.date(from: DateComponents(year: year, month: month)) ?? Date()
            return date.formatted(.dateTime.month(.wide).year().locale(.app))
        }
    )
}
