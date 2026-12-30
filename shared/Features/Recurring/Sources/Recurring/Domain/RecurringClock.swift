import CoreDomain
import Foundation
import RecurringApi

/// The moment and calendar recurring rules are evaluated against; a fixed one in tests.
public protocol RecurringClock {
    var now: Date { get }
    /// The user's calendar: only its time zone matters for days (`CalendarDay`).
    var calendar: Calendar { get }
}

extension RecurringClock {
    /// Today in the user's time zone.
    var today: CalendarDay {
        CalendarDay(now, in: calendar)
    }
}

/// The device's clock and current calendar.
public struct SystemRecurringClock: RecurringClock {
    // MARK: - Public Variables

    public var now: Date { Date() }
    public var calendar: Calendar { .current }

    // MARK: - Constructors

    public init() {}
}
