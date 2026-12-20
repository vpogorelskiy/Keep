#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import Foundation

/// The calendar the app computes weeks with: the device calendar with the user's first day of the week.
///
/// Single source of truth for the First day of week setting (ADR 0044): reads and persists it through
/// `UserDefaultsStorage`, publishes `firstWeekday` for SwiftUI and emits `calendarDidChange` **after**
/// the new value is stored, so subscribers can recompute weeks immediately. Code that groups by
/// weeks takes `calendar` from here instead of `Calendar.current`.
///
/// Thread safety: `calendar` may be read from any thread (it reads a lock-protected copy of the
/// setting); `setFirstWeekday` and `firstWeekday` belong to the main actor.
public final class AppCalendar: ObservableObject, @unchecked Sendable {
    // MARK: - Public Variables

    @Published public private(set) var firstWeekday: FirstWeekday

    /// `Calendar.current` with `firstWeekday` applied. Read it each time: it follows locale and
    /// time zone changes.
    public var calendar: Calendar {
        lock.lock()
        defer { lock.unlock() }
        return Self.calendar(firstWeekday: storedFirstWeekday)
    }

    /// Emits when weeks must be recomputed.
    ///
    /// After `firstWeekday` changed (unlike `$firstWeekday`, which emits before the value is set), or after
    /// the system locale or time zone changed.
    public var calendarDidChange: AnyPublisher<Void, Never> {
        calendarDidChangeSubject.eraseToAnyPublisher()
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

        environmentObservers = [
            NSLocale.currentLocaleDidChangeNotification,
            .NSSystemTimeZoneDidChange
        ].map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.calendarDidChangeSubject.send()
            }
        }
    }

    deinit {
        environmentObservers.forEach(NotificationCenter.default.removeObserver)
    }

    // MARK: - Public Methods

    /// Saves the first weekday and announces the calendar change.
    ///
    /// Setting the current value does nothing.
    @MainActor
    public func setFirstWeekday(_ newValue: FirstWeekday) {
        lock.lock()
        let current = storedFirstWeekday
        storedFirstWeekday = newValue
        lock.unlock()
        guard newValue != current else { return }
        storage.firstWeekday = newValue
        firstWeekday = newValue
        calendarDidChangeSubject.send()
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
    private let calendarDidChangeSubject = PassthroughSubject<Void, Never>()
    private let lock = NSLock()
    /// `firstWeekday` behind `lock`, for `calendar` readers off the main thread.
    private var storedFirstWeekday: FirstWeekday
    private var environmentObservers: [NSObjectProtocol] = []
}
