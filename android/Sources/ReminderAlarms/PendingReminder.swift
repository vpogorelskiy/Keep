import CoreDomain
import Foundation
import RecurringApi

/// A reminder that waits for its time, as it is kept in the file.
///
/// The time is a wall-clock time without a zone, so it holds when the device's time zone changes.
public struct PendingReminder: Codable, Equatable, Sendable {
    // MARK: - Public Variables

    public let identifier: String
    public let body: String
    public let ruleId: String
    public let occurrenceDay: CalendarDay

    // MARK: - Constructors

    /// - Returns: `nil` when the request's date misses a part or doesn't exist.
    init?(_ request: RecurringReminderRequest) {
        let date = request.dateComponents
        guard let year = date.year, let month = date.month, let day = date.day,
              let fireDay = CalendarDay(year: year, month: month, day: day),
              let hour = date.hour, let minute = date.minute
        else { return nil }
        identifier = request.identifier
        body = request.body
        ruleId = request.reference.ruleId
        occurrenceDay = request.reference.occurrenceDay
        self.fireDay = fireDay
        self.hour = hour
        self.minute = minute
    }

    // MARK: - Public Methods

    /// When the reminder is due in `calendar`'s time zone; a time the clock skips becomes the next one that exists.
    func fireDate(in calendar: Calendar) -> Date {
        let midnight = fireDay.startDate(in: calendar)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: midnight) ?? midnight
    }

    /// The moment from which the reminder isn't posted any more: its text says "today".
    ///
    /// An hour into the next day, because an alarm shortly before midnight can come that late.
    func expiryDate(in calendar: Calendar) -> Date {
        fireDay.adding(days: 1).startDate(in: calendar).addingTimeInterval(Constants.graceAfterMidnight)
    }

    // MARK: - Private Variables

    private let fireDay: CalendarDay
    private let hour: Int
    private let minute: Int

    // MARK: - Constants

    private enum Constants {
        static let graceAfterMidnight: TimeInterval = 3_600
    }
}
