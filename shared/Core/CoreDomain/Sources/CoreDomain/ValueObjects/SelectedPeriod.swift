import Foundation

/// Type of date period.
public enum DatePeriod: String, CaseIterable {
    case day = "Day"
    case week = "Week"
    case month = "Month"
    case year = "Year"
    case custom = "Custom"
    case allTime = "AllTime"

    // MARK: - Public Variables

    /// Day, Week, Month and Year step with the switcher's arrows; Custom and All time don't.
    public var isNavigable: Bool {
        switch self {
        case .day, .week, .month, .year: true
        case .custom, .allTime: false
        }
    }
}

/// Represents a selected time period with its specific date/range.
public enum SelectedPeriod: Equatable, Hashable {
    case day(Date)
    /// The week containing the date (weeks start on the calendar's first weekday).
    case week(Date)
    case month(Int, year: Int)
    case year(Int)
    /// Whole days from `start`'s day to `end`'s day, both included. Build it with
    /// `customDays(from:to:calendar:)`, which stores both days at midnight with the start first;
    /// ranges and shifts also read a reversed or non-midnight pair as those whole days.
    case custom(start: Date, end: Date)
    /// Every transaction. Its bounds come from the data: see `resolvedRange(allTimeBounds:now:calendar:)`.
    case allTime
}

extension SelectedPeriod {
    /// The kind of this period.
    public var kind: DatePeriod {
        switch self {
        case .day: .day
        case .week: .week
        case .month: .month
        case .year: .year
        case .custom: .custom
        case .allTime: .allTime
        }
    }

    public var isNavigable: Bool {
        kind.isNavigable
    }

    /// The first and last moment of the period. `.allTime` has no bounds of its own and spans
    /// `Date.distantPast`…`Date.distantFuture`, so a date filter built from it covers every
    /// transaction; titles and charts use `resolvedRange(allTimeBounds:now:calendar:)` instead.
    public func dateRange(calendar: Calendar = .current) -> (Date, Date) {
        switch self {
        case .day(let date):
            return Self.days(from: date, to: date, calendar: calendar)
        case .week(let date):
            let week = Self.week(containing: date, calendar: calendar)
            return (week.start, week.end.addingTimeInterval(-1))
        case let .month(month, year):
            let start = calendar.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
            let end = calendar.date(byAdding: .month, value: 1, to: start) ?? start
            return (start, end.addingTimeInterval(-1))
        case .year(let year):
            let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? Date()
            let end = calendar.date(byAdding: .year, value: 1, to: start) ?? start
            return (start, end.addingTimeInterval(-1))
        case let .custom(start, end):
            return Self.days(from: start, to: end, calendar: calendar)
        case .allTime:
            return (.distantPast, .distantFuture)
        }
    }

    /// The range the period shows: `dateRange`, except that `.allTime` covers whole days from
    /// `allTimeBounds.start` to the later of `allTimeBounds.end` and `now`. `nil` for `.allTime`
    /// without bounds (there are no transactions).
    public func resolvedRange(
        allTimeBounds: DateInterval?,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> (Date, Date)? {
        guard case .allTime = self else { return dateRange(calendar: calendar) }
        guard let allTimeBounds else { return nil }
        return Self.days(from: allTimeBounds.start, to: max(allTimeBounds.end, now), calendar: calendar)
    }

    /// The period of the same kind `count` steps away (negative goes back). A custom range moves by
    /// its own length, so `shifted(by: -1)` is the preceding range of equal length. All time stays.
    public func shifted(by count: Int, calendar: Calendar = .current) -> SelectedPeriod {
        switch self {
        case .day(let date):
            return .day(calendar.date(byAdding: .day, value: count, to: date) ?? date)
        case .week(let date):
            return .week(calendar.date(byAdding: .weekOfYear, value: count, to: date) ?? date)
        case let .month(month, year):
            let date = calendar.date(from: DateComponents(year: year, month: month)) ?? Date()
            let shifted = calendar.date(byAdding: .month, value: count, to: date) ?? date
            let components = calendar.dateComponents([.year, .month], from: shifted)
            return .month(components.month ?? month, year: components.year ?? year)
        case .year(let year):
            return .year(year + count)
        case let .custom(start, end):
            let days = Self.dayCount(from: start, to: end, calendar: calendar) * count
            return .customDays(
                from: calendar.date(byAdding: .day, value: days, to: start) ?? start,
                to: calendar.date(byAdding: .day, value: days, to: end) ?? end,
                calendar: calendar
            )
        case .allTime:
            return .allTime
        }
    }

    /// The period of `kind` that contains `date`. Custom gives the single day `date`.
    public static func containing(
        _ date: Date,
        kind: DatePeriod,
        calendar: Calendar = .current
    ) -> SelectedPeriod {
        let year = calendar.component(.year, from: date)
        switch kind {
        case .day: return .day(date)
        case .week: return .week(week(containing: date, calendar: calendar).start)
        case .month: return .month(calendar.component(.month, from: date), year: year)
        case .year: return .year(year)
        case .custom: return .customDays(from: date, to: date, calendar: calendar)
        case .allTime: return .allTime
        }
    }

    /// A custom range of whole days: both days at the start of the day, the earlier one first.
    public static func customDays(
        from start: Date,
        to end: Date,
        calendar: Calendar = .current
    ) -> SelectedPeriod {
        let (first, last) = start <= end ? (start, end) : (end, start)
        return .custom(start: calendar.startOfDay(for: first), end: calendar.startOfDay(for: last))
    }

    /// The same period under a calendar with another first weekday. A week that contained `now`
    /// becomes the current week of `newCalendar`; another week becomes the one around its middle day.
    /// Other kinds don't depend on the first weekday and stay as they are.
    public func rebased(
        from oldCalendar: Calendar,
        to newCalendar: Calendar,
        now: Date
    ) -> SelectedPeriod {
        guard case .week(let date) = self else { return self }
        let oldWeek = Self.week(containing: date, calendar: oldCalendar)
        if oldWeek.start <= now, now < oldWeek.end {
            return .containing(now, kind: .week, calendar: newCalendar)
        }
        let middle = oldCalendar.date(byAdding: .day, value: Constants.middleDayOffset, to: oldWeek.start) ?? date
        return .containing(middle, kind: .week, calendar: newCalendar)
    }

    /// The calendar week around `date` (starts on the calendar's first weekday).
    static func week(containing date: Date, calendar: Calendar) -> DateInterval {
        calendar.dateInterval(of: .weekOfYear, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), duration: Constants.weekDuration)
    }

    /// The first moment of `start`'s day and the last moment of `end`'s day.
    static func days(
        from start: Date,
        to end: Date,
        calendar: Calendar
    ) -> (Date, Date) {
        let first = calendar.startOfDay(for: min(start, end))
        let lastDay = calendar.startOfDay(for: max(start, end))
        let afterLast = calendar.date(byAdding: .day, value: 1, to: lastDay) ?? lastDay
        return (first, afterLast.addingTimeInterval(-1))
    }

    /// The number of days from `start`'s day to `end`'s day, both included.
    static func dayCount(
        from start: Date,
        to end: Date,
        calendar: Calendar
    ) -> Int {
        let first = calendar.startOfDay(for: min(start, end))
        let last = calendar.startOfDay(for: max(start, end))
        return (calendar.dateComponents([.day], from: first, to: last).day ?? 0) + 1
    }

    private enum Constants {
        static let weekDuration: TimeInterval = 7 * 24 * 60 * 60
        /// From a week's first day to its middle (fourth) day.
        static let middleDayOffset = 3
    }
}
