import CoreUtilities
import Foundation

/// The calendar a `DateSwitcherViewModel` computes weeks with.
///
/// The feature that owns the switcher passes the app's First day of week setting (`AppCalendar`) in as a
/// closure, so the switcher doesn't depend on where the setting lives. The owning screen's view model
/// follows the setting's stream and calls ``DateSwitcherViewModel/calendarDidChange()``.
public struct PeriodCalendar {
    // MARK: - Public Variables

    /// `Calendar.app`: previews, tests, and switchers without weeks.
    public static let standard = PeriodCalendar { .app }

    public let current: () -> Calendar

    // MARK: - Constructors

    public init(current: @escaping () -> Calendar) {
        self.current = current
    }
}
