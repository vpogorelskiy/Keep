import Foundation

/// A day of the Gregorian calendar, without a time or time zone: "16 Nov 2026" wherever you are.
///
/// Recurring rules are scheduled in days, so a rule made in Berlin falls on the same days in New York
/// and an occurrence gets the same id on every device (`OccurrenceID`). The stored form is
/// `yyyy-MM-dd` (`stringValue`), part of the sync file format (`docs/contracts/sync-document.md`).
/// Day arithmetic is pure integer math (no `Calendar`), so it can't shift across DST changes; a
/// `Calendar` is only needed to turn a moment into a day or back.
public struct CalendarDay: Hashable, Comparable, Sendable {
    // MARK: - Public Variables

    public let year: Int
    /// 1...12.
    public let month: Int
    /// 1...31, valid for the month.
    public let day: Int

    /// The years a day can be stored in (`yyyy-MM-dd` has four digits). `adding(days:)` and
    /// `adding(months:)` can step outside it; such a day has no valid stored form.
    public static let storableYears = Constants.years

    /// True when the year fits the stored form (see `storableYears`).
    public var isStorable: Bool {
        Self.storableYears.contains(year)
    }

    /// The stored form, `yyyy-MM-dd` with a four-digit year.
    public var stringValue: String {
        String(format: Constants.format, year, month, day)
    }

    // MARK: - Constructors

    /// Nil when the components aren't a real day (`2026-02-30`) or the year has more than four digits.
    public init?(
        year: Int,
        month: Int,
        day: Int
    ) {
        guard Constants.years.contains(year),
              Constants.months.contains(month),
              (1...Self.daysInMonth(year: year, month: month)).contains(day)
        else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// Parses the stored form `yyyy-MM-dd` strictly: exactly 4-2-2 ASCII digits and a real day.
    public init?(string: String) {
        let parts = string.split(separator: Constants.separator, omittingEmptySubsequences: false)
        guard parts.count == Constants.componentLengths.count,
              zip(parts, Constants.componentLengths).allSatisfy({ part, length in
                  part.count == length && part.allSatisfy { $0.isASCII && $0.isWholeNumber }
              }),
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2])
        else { return nil }
        self.init(year: year, month: month, day: day)
    }

    /// The day `date` falls on in `calendar`'s time zone. Days are always Gregorian, whatever
    /// calendar the user has chosen (Buddhist, Japanese…): only the time zone is taken from it.
    public init(
        _ date: Date,
        in calendar: Calendar
    ) {
        let components = Self.gregorian(timeZone: calendar.timeZone).dateComponents([.year, .month, .day], from: date)
        self.init(daysSinceEpoch: Self.daysSinceEpoch(
            year: components.year ?? Constants.epochYear,
            month: components.month ?? Constants.months.lowerBound,
            day: components.day ?? 1
        ))
    }

    // MARK: - Public Methods

    /// The first moment of the day in `calendar`'s time zone (not always midnight: some zones skip
    /// it on a DST change).
    public func startDate(in calendar: Calendar) -> Date {
        let gregorian = Self.gregorian(timeZone: calendar.timeZone)
        // Noon exists in every time zone on every day; midnight doesn't always (DST at midnight).
        let components = DateComponents(year: year, month: month, day: day, hour: Constants.noonHour)
        guard let noon = gregorian.date(from: components) else {
            // A valid Gregorian day always converts; fall back to the epoch arithmetic just in case.
            return Date(timeIntervalSince1970: Double(daysSinceEpoch) * Constants.secondsPerDay)
        }
        return gregorian.startOfDay(for: noon)
    }

    /// The day `days` later (earlier when negative). May leave `storableYears`.
    public func adding(days: Int) -> CalendarDay {
        CalendarDay(daysSinceEpoch: daysSinceEpoch + days)
    }

    /// Whole days from `self` to `other` (negative when `other` is earlier).
    public func days(to other: CalendarDay) -> Int {
        other.daysSinceEpoch - daysSinceEpoch
    }

    /// The day `months` later.
    ///
    /// On the same day of the month or the month's last day when it is shorter (31 Jan + 1 month = 28/29
    /// Feb). May leave `storableYears`.
    public func adding(months: Int) -> CalendarDay {
        let monthIndex = year * Constants.monthsPerYear + (month - 1) + months
        let newYear = Self.floorDiv(monthIndex, Constants.monthsPerYear)
        let newMonth = monthIndex - newYear * Constants.monthsPerYear + 1
        let newDay = min(day, Self.daysInMonth(year: newYear, month: newMonth))
        return CalendarDay(unchecked: newYear, month: newMonth, day: newDay)
    }

    /// Whole months from `self`'s month to `other`'s month, ignoring the days.
    public func months(to other: CalendarDay) -> Int {
        (other.year - year) * Constants.monthsPerYear + (other.month - month)
    }

    /// Number of days in `month` of `year` (Gregorian leap years).
    public static func daysInMonth(
        year: Int,
        month: Int
    ) -> Int {
        switch month {
        case Constants.february:
            return isLeapYear(year) ? Constants.leapFebruaryDays : Constants.februaryDays
        case Constants.april, Constants.june, Constants.september, Constants.november:
            return Constants.shortMonthDays
        default:
            return Constants.longMonthDays
        }
    }

    /// Returns whether `year` is a leap year of the Gregorian calendar.
    public static func isLeapYear(_ year: Int) -> Bool {
        (year % Constants.leapCycle == 0 && year % Constants.centuryCycle != 0) || year % Constants.gregorianCycle == 0
    }

    public static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    // MARK: - Private Variables

    /// Days since 1970-01-01 (negative before).
    private var daysSinceEpoch: Int {
        Self.daysSinceEpoch(year: year, month: month, day: day)
    }

    // MARK: - Constants

    private enum Constants {
        static let format = "%04d-%02d-%02d"
        static let separator: Character = "-"
        static let componentLengths = [4, 2, 2]
        static let years = 1...9999
        static let months = 1...12
        static let monthsPerYear = 12
        static let epochYear = 1970
        static let noonHour = 12
        static let secondsPerDay = 86_400.0
        static let february = 2
        static let april = 4
        static let june = 6
        static let september = 9
        static let november = 11
        static let februaryDays = 28
        static let leapFebruaryDays = 29
        static let shortMonthDays = 30
        static let longMonthDays = 31
        static let leapCycle = 4
        static let centuryCycle = 100
        static let gregorianCycle = 400
    }
}

// MARK: - CustomStringConvertible

extension CalendarDay: CustomStringConvertible {
    public var description: String { stringValue }
}

// MARK: - Codable

/// Encodes as the stored string `yyyy-MM-dd`; anything else fails to decode.
extension CalendarDay: Codable {
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        guard let day = CalendarDay(string: string) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a yyyy-MM-dd day: \(string)")
        }
        self = day
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(stringValue)
    }
}

// MARK: - Private Methods

private extension CalendarDay {
    /// The constants of Howard Hinnant's "chrono-compatible low-level date algorithms".
    ///
    /// Days are counted in 400-year eras starting on 1 March, so leap days fall at the end of a year.
    enum Civil {
        static let daysPerEra = 146_097
        static let yearsPerEra = 400
        static let daysPerYear = 365
        static let daysPer4Years = 1_460
        static let daysPerCentury = 36_524
        static let lastDayOfEra = 146_096
        static let epochShift = 719_468
        static let monthsBeforeMarch = 2
        static let marchBasedShift = 9
        static let monthsAfterFebruary = 3
        static let firstJanuaryMonthIndex = 10
        static let monthLengthNumerator = 153
        static let monthLengthDenominator = 5
        static let monthLengthOffset = 2
    }

    /// Only for components already known to be valid.
    init(
        unchecked year: Int,
        month: Int,
        day: Int
    ) {
        self.year = year
        self.month = month
        self.day = day
    }

    init(daysSinceEpoch: Int) {
        let shifted = daysSinceEpoch + Civil.epochShift
        let era = Self.floorDiv(shifted, Civil.daysPerEra)
        let dayOfEra = shifted - era * Civil.daysPerEra
        let yearOfEra = (dayOfEra - dayOfEra / Civil.daysPer4Years + dayOfEra / Civil.daysPerCentury
            - dayOfEra / Civil.lastDayOfEra) / Civil.daysPerYear
        let dayOfYear = dayOfEra - (Civil.daysPerYear * yearOfEra + yearOfEra / Constants.leapCycle - yearOfEra / Constants.centuryCycle)
        let marchBasedMonth = (Civil.monthLengthDenominator * dayOfYear + Civil.monthLengthOffset) / Civil.monthLengthNumerator
        let day = dayOfYear - (Civil.monthLengthNumerator * marchBasedMonth + Civil.monthLengthOffset)
            / Civil.monthLengthDenominator + 1
        let month = marchBasedMonth < Civil.firstJanuaryMonthIndex
            ? marchBasedMonth + Civil.monthsAfterFebruary
            : marchBasedMonth - Civil.marchBasedShift
        let year = yearOfEra + era * Civil.yearsPerEra + (month <= Civil.monthsBeforeMarch ? 1 : 0)
        self.init(unchecked: year, month: month, day: day)
    }

    static func daysSinceEpoch(
        year: Int,
        month: Int,
        day: Int
    ) -> Int {
        let marchBasedYear = month <= Civil.monthsBeforeMarch ? year - 1 : year
        let era = floorDiv(marchBasedYear, Civil.yearsPerEra)
        let yearOfEra = marchBasedYear - era * Civil.yearsPerEra
        let marchBasedMonth = month > Civil.monthsBeforeMarch
            ? month - Civil.monthsAfterFebruary
            : month + Civil.marchBasedShift
        let dayOfYear = (Civil.monthLengthNumerator * marchBasedMonth + Civil.monthLengthOffset) / Civil.monthLengthDenominator + day - 1
        let dayOfEra = yearOfEra * Civil.daysPerYear + yearOfEra / Constants.leapCycle - yearOfEra / Constants.centuryCycle + dayOfYear
        return era * Civil.daysPerEra + dayOfEra - Civil.epochShift
    }

    static func floorDiv(_ value: Int, _ divisor: Int) -> Int {
        let quotient = value / divisor
        return value % divisor < 0 ? quotient - 1 : quotient
    }

    static func gregorian(timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}
