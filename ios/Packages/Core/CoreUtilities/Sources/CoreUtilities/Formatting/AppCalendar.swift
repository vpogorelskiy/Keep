import Foundation
import Observation

/// The calendar the app computes weeks with: the device calendar with the user's first day of the week.
///
/// Single source of truth for the First day of week setting (ADR 0044): reads and persists it through
/// `UserDefaultsStorage`. Reads of ``firstWeekday`` register with observation, also through ``calendar``,
/// which AppUI puts in the environment, and ``calendarUpdates()`` streams the calendar to readers that
/// recompute stored state. Code that groups by weeks takes `calendar` from here instead of
/// `Calendar.current`.
///
/// Thread safety: `calendar` (it reads a lock-protected copy of the setting) and ``calendarUpdates()``
/// may be read from any thread; ``firstWeekday`` and writing belong to the main actor.
@Observable
public final class AppCalendar: @unchecked Sendable {
    // MARK: - Public Variables

    public private(set) var firstWeekday: FirstWeekday

    /// `Calendar.current` with `firstWeekday` applied. Read it each time: it follows locale and
    /// time zone changes.
    public var calendar: Calendar {
        // Registers the read with observation, although the value comes from the locked copy.
        access(keyPath: \.firstWeekday)
        return Self.calendar(firstWeekday: lock.withLock { storedFirstWeekday })
    }

    // MARK: - Constructors

    /// - Parameter storage: Where the selected first day of the week is persisted.
    public init(storage: UserDefaultsStorageProtocol) {
        self.storage = storage
        let stored: Int? = storage.value(forKey: UserDefaultsKey.firstWeekday.rawValue)
        if let stored, FirstWeekday(rawValue: stored) == nil {
            Logger.shared.info("[AppCalendar] Unknown stored first weekday \(stored); using the system default")
        }
        let firstWeekday = storage.firstWeekday
        self.firstWeekday = firstWeekday
        self.storedFirstWeekday = firstWeekday
        self.calendarBroadcast = ValueBroadcast(Self.calendar(firstWeekday: firstWeekday))

        environmentObservers = [
            NSLocale.currentLocaleDidChangeNotification,
            .NSSystemTimeZoneDidChange
        ].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.environmentDidChange()
            }
        }
    }

    deinit {
        environmentObservers.forEach(NotificationCenter.default.removeObserver)
    }

    // MARK: - Public Methods

    /// Streams the calendar: the current one first, then it after the first weekday, the system
    /// locale or the time zone changed.
    public func calendarUpdates() -> AsyncStream<Calendar> {
        calendarBroadcast.updates()
    }

    /// Saves the first weekday and announces the calendar change.
    ///
    /// Setting the current value does nothing.
    @MainActor
    public func setFirstWeekday(_ newValue: FirstWeekday) {
        guard newValue != firstWeekday else { return }
        storage.firstWeekday = newValue
        lock.withLock { storedFirstWeekday = newValue }
        firstWeekday = newValue
        calendarBroadcast.send(Self.calendar(firstWeekday: newValue))
    }

    /// `Calendar.current` with `firstWeekday` applied (`.system` keeps the device's).
    public static func calendar(firstWeekday: FirstWeekday) -> Calendar {
        var calendar = Calendar.current
        if let weekday = firstWeekday.weekday {
            calendar.firstWeekday = weekday
        }
        return calendar
    }

    // MARK: - Private Variables

    private let storage: UserDefaultsStorageProtocol
    private let calendarBroadcast: ValueBroadcast<Calendar>
    private let lock = NSLock()
    /// ``firstWeekday`` behind `lock`, for ``calendar`` readers off the main thread.
    @ObservationIgnored private var storedFirstWeekday: FirstWeekday
    private var environmentObservers: [NSObjectProtocol] = []
}

// MARK: - Private Methods

private extension AppCalendar {
    /// A locale or time zone change replaces `Calendar.current`; the first weekday stays.
    func environmentDidChange() {
        calendarBroadcast.send(Self.calendar(firstWeekday: firstWeekday))
    }
}
