import Assets
import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi

/// The schedule texts only the Recurring screens use: the Every row, the Repeat sheet's summary and
/// short dates. `frequencyName` and `frequencyText` are in RecurringApi (Transactions shows them too).
extension RepeatFormatting {
    // MARK: - Public Methods

    /// "1 month", "2 weeks": the value of the Every row.
    public static func intervalText(
        _ frequency: RecurrenceFrequency,
        interval: Int
    ) -> String? {
        switch frequency {
        case .daily: Strings.Recurring.days(interval)
        case .weekly: Strings.Recurring.weeks(interval)
        case .monthly: Strings.Recurring.months(interval)
        case .yearly: Strings.Recurring.years(interval)
        case .unsupported: nil
        }
    }

    /// "Every month on the 16th. Next: 16 Dec.": the Repeat sheet's summary. The anchor (weekday,
    /// day of the month, day and month) comes from the schedule's start; "Next" is left out when the
    /// schedule has no day left. The year is added to "Next" when it isn't `today`'s.
    public static func summary(
        schedule: RecurrenceSchedule,
        next: CalendarDay?,
        today: CalendarDay,
        calendar: Calendar = .app,
        locale: Locale = .app
    ) -> String? {
        guard let cadence = cadenceText(schedule.frequency, interval: schedule.interval) else { return nil }
        let start = schedule.startDate.startDate(in: calendar)
        let first: String
        switch schedule.frequency {
        case .daily:
            first = Strings.Recurring.summaryDaily(cadence: cadence)
        case .weekly:
            first = Strings.Recurring.summaryWeekly(
                cadence: cadence,
                weekday: formatter(template: Constants.weekdayTemplate, calendar: calendar, locale: locale).string(from: start)
            )
        case .monthly:
            first = Strings.Recurring.summaryMonthly(cadence: cadence, day: ordinal(schedule.startDate.day, locale: locale))
        case .yearly:
            first = Strings.Recurring.summaryYearly(
                cadence: cadence,
                date: formatter(template: Constants.dayMonthTemplate, calendar: calendar, locale: locale).string(from: start)
            )
        case .unsupported:
            return nil
        }
        guard let next else { return first }
        return Strings.Recurring.summaryWithNext(first, next: shortDate(next, today: today, calendar: calendar, locale: locale))
    }

    /// "16 Dec", or "16 Dec 2027" in another year than `today`'s.
    public static func shortDate(
        _ day: CalendarDay,
        today: CalendarDay,
        calendar: Calendar = .app,
        locale: Locale = .app
    ) -> String {
        let template = day.year == today.year ? Constants.shortDayMonthTemplate : Constants.shortDayMonthYearTemplate
        return formatter(template: template, calendar: calendar, locale: locale).string(from: day.startDate(in: calendar))
    }

    // MARK: - Constants

    private enum Constants {
        static let weekdayTemplate = "EEEE"
        static let dayMonthTemplate = "dMMMM"
        static let shortDayMonthTemplate = "dMMM"
        static let shortDayMonthYearTemplate = "dMMMy"
    }
}

// MARK: - Private Methods

private extension RepeatFormatting {
    /// "Every month" for an interval of 1, "Every 2 months" otherwise: the summary's start.
    static func cadenceText(
        _ frequency: RecurrenceFrequency,
        interval: Int
    ) -> String? {
        guard interval > 1 else {
            return switch frequency {
            case .daily: Strings.Recurring.everyDay
            case .weekly: Strings.Recurring.everyWeek
            case .monthly: Strings.Recurring.everyMonth
            case .yearly: Strings.Recurring.everyYear
            case .unsupported: nil
            }
        }
        return frequencyText(frequency, interval: interval)
    }

    static func formatter(
        template: String,
        calendar: Calendar,
        locale: Locale
    ) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter
    }

    /// "16th", "16.": the day of the month as the locale writes ordinals.
    static func ordinal(
        _ number: Int,
        locale: Locale
    ) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: number)) ?? String(number)
    }
}
