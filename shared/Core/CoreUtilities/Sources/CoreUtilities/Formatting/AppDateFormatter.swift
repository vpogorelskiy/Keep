#if canImport(SkipFuse)
import SkipFuse
#endif
import Foundation
import Observation

/// Formats user-visible dates according to the selected ``AppDateFormat``.
///
/// Single source of truth for the date format setting: reads and persists it through
/// `UserDefaultsStorage`. Reads of ``format`` register with observation (also through the
/// formatting functions, from whatever calls them in a view's `body`), and ``formatUpdates()``
/// streams the format to readers that re-derive stored state.
///
/// Fixed formats always use the Gregorian calendar, and numeric ones Western digits, so they
/// look as documented in ``AppDateFormat``. The system formats follow the locale's calendar and digits.
@Observable
public final class AppDateFormatter {
    // MARK: - Public Variables

    public private(set) var format: AppDateFormat

    // MARK: - Constructors

    /// - Parameters:
    ///   - storage: Where the selected format is persisted.
    ///   - locale: Locale used for month names and the system formats; `nil` follows `Locale.app`.
    public init(
        storage: UserDefaultsStorageProtocol,
        locale: Locale? = nil
    ) {
        self.storage = storage
        self.fixedLocale = locale
        let format = storage.appDateFormat
        self.format = format
        self.formatBroadcast = ValueBroadcast(format)

        environmentObservers = [
            NSLocale.currentLocaleDidChangeNotification,
            .NSSystemTimeZoneDidChange,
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

    /// Streams the selected format: the current one first, then it after every change.
    ///
    /// A system locale or time zone change sends the current format again: the formatter cache is
    /// rebuilt then, so readers re-format even though the value is the same.
    public func formatUpdates() -> AsyncStream<AppDateFormat> {
        formatBroadcast.updates()
    }

    /// Saves the date format and announces the change.
    ///
    /// Setting the current format does nothing.
    public func setFormat(_ newFormat: AppDateFormat) {
        guard newFormat != format else { return }
        storage.appDateFormat = newFormat
        format = newFormat
        formatBroadcast.send(newFormat)
    }

    /// Formats a single day using the selected format.
    public func string(fromDay date: Date) -> String {
        string(fromDay: date, format: format)
    }

    /// Formats a single day using an explicit format (e.g. for previews in the format picker).
    public func string(fromDay date: Date, format: AppDateFormat) -> String {
        let formatter = cachedFormatter(key: "day.\(format.rawValue)", format: format) { formatter in
            switch format.dayStyle {
            case .localized(let style):
                formatter.dateStyle = style
                formatter.timeStyle = .none
            case .pattern(let pattern):
                formatter.dateFormat = pattern
            }
        }
        return formatter.string(from: date)
    }

    /// Formats a month of a year: numeric formats give e.g. "10.2026", textual ones "October 2026".
    ///
    /// `.systemShort` is numeric when the locale's own date style is numeric (e.g. "30.10.2026").
    /// `month` and `year` are components of `Calendar.current`.
    public func string(fromMonth month: Int, year: Int) -> String {
        let format = format
        let locale = locale
        let formatter = cachedFormatter(key: "month.\(format.rawValue)", format: format) { formatter in
            switch format.monthStyle {
            case .pattern(let pattern):
                formatter.dateFormat = pattern
            case .localeDerived:
                if let pattern = Self.numericMonthPattern(in: locale) {
                    formatter.dateFormat = pattern
                } else {
                    formatter.setLocalizedDateFormatFromTemplate(Constants.monthTemplate)
                }
            case .monthName:
                formatter.setLocalizedDateFormatFromTemplate(Constants.monthTemplate)
            }
        }
        let date = Calendar.current.date(from: DateComponents(year: year, month: month)) ?? Date()
        return formatter.string(from: date)
    }

    // MARK: - Private Variables

    @ObservationIgnored private var storage: UserDefaultsStorageProtocol
    private let fixedLocale: Locale?
    private let formatBroadcast: ValueBroadcast<AppDateFormat>
    /// Bumped when the system locale or time zone changed, which rebuilds the formatter cache.
    ///
    /// Read by ``cachedFormatter`` so a view that formats through here redraws then, although
    /// ``format`` kept its value.
    private var formattingRevision = 0
    private let lock = NSLock()
    /// Filled while views draw, so observing it would redraw every view that shows a date.
    @ObservationIgnored private var formatters: [String: DateFormatter] = [:]
    @ObservationIgnored private var environmentObservers: [NSObjectProtocol] = []
    private var locale: Locale { fixedLocale ?? AppLocale.settings?.locale ?? .autoupdatingCurrent }

    private enum Constants {
        static let monthTemplate = "LLLLyyyy"
        static let dayThenSeparator = "d+[^A-Za-z']+"
        static let separatorThenDay = "[^A-Za-z']+d+"
        static let numericLocale = Locale(identifier: "en_US_POSIX")
    }
}

// MARK: - Private Methods

private extension AppDateFormatter {
    func cachedFormatter(
        key: String,
        format: AppDateFormat,
        configure: (DateFormatter) -> Void
    ) -> DateFormatter {
        _ = formattingRevision
        lock.lock()
        defer { lock.unlock() }
        if let formatter = formatters[key] {
            return formatter
        }
        let formatter = DateFormatter()
        formatter.locale = format.isNumeric ? Constants.numericLocale : locale
        if !format.followsLocale {
            formatter.calendar = Calendar(identifier: .gregorian)
        }
        formatter.timeZone = .autoupdatingCurrent
        configure(formatter)
        formatters[key] = formatter
        return formatter
    }

    /// The locale's medium date pattern (used by `.systemShort`) without the day, e.g. "dd.MM.y" → "MM.y",
    /// or `nil` when that pattern shows the month as a name.
    static func numericMonthPattern(in locale: Locale) -> String? {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        let pattern = formatter.dateFormat ?? ""
        guard !pattern.contains("MMM"), !pattern.contains("LLL") else { return nil }

        // Drop the day field together with one adjacent separator, keeping the locale's order.
        // The separator before the day goes first, so a trailing day ("y. M. d.") keeps the
        // month's own suffix ("y. M."); a leading day ("dd.MM.y") falls through to the next.
        for dayWithSeparator in [Constants.separatorThenDay, Constants.dayThenSeparator] {
            if let range = pattern.range(of: dayWithSeparator, options: .regularExpression) {
                return pattern.replacingCharacters(in: range, with: "")
            }
        }
        return nil
    }

    func environmentDidChange() {
        lock.lock()
        formatters.removeAll()
        lock.unlock()
        formattingRevision += 1
        formatBroadcast.send(format)
    }
}
