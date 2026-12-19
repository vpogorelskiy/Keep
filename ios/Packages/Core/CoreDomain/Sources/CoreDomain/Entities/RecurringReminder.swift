import Foundation

/// The reminder settings of one recurring rule on this device, private or shared.
///
/// They say whether to notify on the due day, and when. Reminders are per device, so they live only in the
/// local store.
public struct RecurringReminder: Hashable, Sendable {
    // MARK: - Public Variables

    /// 9:00, the time a new reminder starts with.
    public static let defaultTimeOfDayMinutes = Constants.defaultHour * Constants.minutesPerHour
    /// Minutes after midnight a reminder can fire at: 0:00 through 23:59.
    public static let validTimeOfDayMinutes = 0...(Constants.hoursPerDay * Constants.minutesPerHour - 1)

    public let ruleId: String
    public var isEnabled: Bool
    /// Minutes after midnight, local time: always within `validTimeOfDayMinutes` (a value outside is
    /// clamped, at init and on every change).
    public var timeOfDayMinutes: Int {
        didSet { timeOfDayMinutes = Self.clamped(timeOfDayMinutes) }
    }

    // MARK: - Constructors

    public init(
        ruleId: String,
        isEnabled: Bool,
        timeOfDayMinutes: Int = RecurringReminder.defaultTimeOfDayMinutes
    ) {
        self.ruleId = ruleId
        self.isEnabled = isEnabled
        self.timeOfDayMinutes = Self.clamped(timeOfDayMinutes)
    }

    // MARK: - Constants

    private enum Constants {
        static let defaultHour = 9
        static let minutesPerHour = 60
        static let hoursPerDay = 24
    }
}

// MARK: - Private Methods

private extension RecurringReminder {
    static func clamped(_ minutes: Int) -> Int {
        min(max(minutes, validTimeOfDayMinutes.lowerBound), validTimeOfDayMinutes.upperBound)
    }
}
