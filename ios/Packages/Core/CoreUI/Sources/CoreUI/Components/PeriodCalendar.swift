#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import Foundation

/// The calendar a `DateSwitcherViewModel` computes weeks with, and when it changes.
///
/// CoreUI has no dependency on CoreUtilities, so the app's First day of week setting (`AppCalendar`)
/// is passed in as a closure by the feature that owns the switcher.
public struct PeriodCalendar {
    // MARK: - Public Variables

    /// `Calendar.current` and no changes: previews, tests, and switchers without weeks.
    public static let standard = PeriodCalendar { .current }

    public let current: () -> Calendar
    /// Emits after the calendar changed (first weekday, locale or time zone).
    public let changes: AnyPublisher<Void, Never>

    // MARK: - Constructors

    public init(
        current: @escaping () -> Calendar,
        changes: AnyPublisher<Void, Never> = Empty().eraseToAnyPublisher()
    ) {
        self.current = current
        self.changes = changes
    }
}
