import Foundation

/// The first day of the week the user picked in Settings. Raw values are `Calendar` weekday numbers
/// (1 = Sunday … 7 = Saturday); `.system` (0) follows the device's region.
public enum FirstWeekday: Int, CaseIterable, Identifiable, Sendable {
    case system = 0
    case sunday = 1
    case monday
    case tuesday
    case wednesday
    case thursday
    case friday
    case saturday

    // MARK: - Public Variables

    public var id: Int { rawValue }

    /// The `Calendar.firstWeekday` value, or `nil` for `.system`.
    public var weekday: Int? {
        self == .system ? nil : rawValue
    }

    /// The seven weekdays starting with `calendar`'s first weekday, the order a picker lists them in.
    public static func weekdays(in calendar: Calendar) -> [FirstWeekday] {
        let days = allCases.filter { $0 != .system }
        let start = days.firstIndex { $0.rawValue == calendar.firstWeekday } ?? 0
        return Array(days[start...] + days[..<start])
    }

    // MARK: - Public Methods

    /// The weekday's standalone name in `calendar`'s locale, e.g. "Monday"; `nil` for `.system`.
    public func name(in calendar: Calendar) -> String? {
        guard let weekday else { return nil }
        let symbols = calendar.standaloneWeekdaySymbols
        return symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : nil
    }
}
