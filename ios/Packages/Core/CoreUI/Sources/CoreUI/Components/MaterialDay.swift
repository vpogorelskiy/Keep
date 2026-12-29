import Foundation

/// Converts days for Material's date pickers, which name a day by its midnight in UTC.
enum MaterialDay {
    /// The UTC midnight, in milliseconds, of `date`'s day in `calendar`.
    static func milliseconds(
        for date: Date,
        in calendar: Calendar
    ) -> Int64 {
        let day = calendar.dateComponents([.era, .year, .month, .day], from: date)
        let midnight = utcCalendar(like: calendar).date(from: day) ?? date
        return Int64(midnight.timeIntervalSince1970) * Constants.millisecondsPerSecond
    }

    /// `date` moved to the day that Material names `milliseconds`, at the same time of day.
    static func date(
        _ date: Date,
        movedToMilliseconds milliseconds: Int64,
        in calendar: Calendar
    ) -> Date {
        let day = self.date(fromMilliseconds: milliseconds, in: calendar)
        let time = calendar.dateComponents([.hour, .minute, .second], from: date)
        return calendar.date(
            bySettingHour: time.hour ?? 0,
            minute: time.minute ?? 0,
            second: time.second ?? 0,
            of: day
        ) ?? day
    }

    /// The start, in `calendar`, of the day that Material names `milliseconds`.
    static func date(
        fromMilliseconds milliseconds: Int64,
        in calendar: Calendar
    ) -> Date {
        let midnight = Date(timeIntervalSince1970: TimeInterval(milliseconds / Constants.millisecondsPerSecond))
        let day = utcCalendar(like: calendar).dateComponents([.era, .year, .month, .day], from: midnight)
        return calendar.date(from: day) ?? midnight
    }

    // MARK: - Constants

    private enum Constants {
        static let millisecondsPerSecond: Int64 = 1000
    }
}

// MARK: - Private Methods

private extension MaterialDay {
    static func utcCalendar(like calendar: Calendar) -> Calendar {
        var utc = calendar
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? calendar.timeZone
        return utc
    }
}
