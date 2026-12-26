import Foundation

/// The calendar a `DateSwitcherViewModel` computes weeks with.
///
/// CoreUI has no dependency on CoreUtilities, so the app's First day of week setting (`AppCalendar`)
/// is passed in as a closure by the feature that owns the switcher. The owning screen's view model
/// follows the setting's stream and calls ``DateSwitcherViewModel/calendarDidChange()``.
public struct PeriodCalendar {
    // MARK: - Public Variables

    /// `Calendar.current`: previews, tests, and switchers without weeks.
    public static let standard = PeriodCalendar { .current }

    public let current: () -> Calendar

    // MARK: - Constructors

    public init(current: @escaping () -> Calendar) {
        self.current = current
    }
}
