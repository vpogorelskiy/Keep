import Foundation

/// When a recurring rule falls due: pure day arithmetic, no time zones.
///
/// Occurrence `n` is `startDate + n × interval` units, always computed from the start, never from the
/// previous occurrence, so a short month doesn't shift later ones: monthly from 31 Jan gives 28/29 Feb,
/// then 31 Mar; yearly from 29 Feb gives 28 Feb in common years and 29 Feb in leap years. Occurrences
/// are strictly increasing and none falls after `endDate`.
public struct RecurrenceSchedule: Hashable, Sendable {
    // MARK: - Public Variables

    /// The largest `interval` scheduled ("every 999 months"). The document is untrusted input: a
    /// larger value (another app, a damaged file) makes the rule unsupported instead of overflowing the
    /// day arithmetic.
    public static let maximumInterval = 999

    public let frequency: RecurrenceFrequency
    /// 1...`maximumInterval`.
    public let interval: Int
    public let startDate: CalendarDay
    /// The last day an occurrence may fall on, inclusive.
    public let endDate: CalendarDay?

    // MARK: - Constructors

    /// Nil for a schedule that can't run: an unsupported frequency or an interval outside
    /// 1...`maximumInterval`. An end date before the start is accepted (the schedule just has no
    /// occurrences).
    public init?(
        frequency: RecurrenceFrequency,
        interval: Int,
        startDate: CalendarDay,
        endDate: CalendarDay? = nil
    ) {
        guard frequency.isSupported, (1...Self.maximumInterval).contains(interval) else { return nil }
        self.frequency = frequency
        self.interval = interval
        self.startDate = startDate
        self.endDate = endDate
    }

    // MARK: - Public Methods

    /// Occurrence `index` (0 is the start), ignoring the end date.
    ///
    /// Nil when `index` is negative, so large that the day can't be computed (past `maximumIndex`), or when
    /// the day falls after year 9999 (it has no `yyyy-MM-dd` form, so no occurrence id): the schedule ends
    /// there.
    public func occurrence(at index: Int) -> CalendarDay? {
        guard (0...Constants.maximumIndex).contains(index) else { return nil }
        // Can't overflow: `interval` is capped by `init` and `index` above, but the units come from
        // the document, so check anyway rather than trap.
        let (units, overflow) = index.multipliedReportingOverflow(by: unitsPerStep)
        guard !overflow else { return nil }
        let day: CalendarDay
        switch frequency {
        case .daily, .weekly:
            day = startDate.adding(days: units)
        case .monthly, .yearly:
            day = startDate.adding(months: units)
        case .unsupported:
            // `init` refuses unsupported frequencies.
            return nil
        }
        return day.isStorable ? day : nil
    }

    /// The occurrences from `first` through `last`, both inclusive, in order.
    public func occurrences(
        from first: CalendarDay,
        through last: CalendarDay
    ) -> [CalendarDay] {
        let upperBound = endDate.map { min($0, last) } ?? last
        guard first <= upperBound else { return [] }
        var result: [CalendarDay] = []
        var index = firstIndex(onOrAfter: first)
        while let day = occurrence(at: index), day <= upperBound {
            result.append(day)
            index += 1
        }
        return result
    }

    /// The first occurrence on or after `day`; nil when the schedule ends before it.
    public func nextOccurrence(onOrAfter day: CalendarDay) -> CalendarDay? {
        guard let next = occurrence(at: firstIndex(onOrAfter: day)) else { return nil }
        if let endDate, next > endDate { return nil }
        return next
    }

    /// Up to `limit` latest occurrences on or before `today` and on or after `lowerBound`, oldest first.
    ///
    /// The catch-up after days without the app, capped so a long absence doesn't flood the list with drafts.
    public func latestOccurrences(
        onOrBefore today: CalendarDay,
        notBefore lowerBound: CalendarDay? = nil,
        limit: Int
    ) -> [CalendarDay] {
        guard limit > 0 else { return [] }
        let upperBound = endDate.map { min($0, today) } ?? today
        guard let lastIndex = lastIndex(onOrBefore: upperBound) else { return [] }
        let floor = lowerBound.map { max($0, startDate) } ?? startDate
        var result: [CalendarDay] = []
        var index = lastIndex
        while result.count < limit, let day = occurrence(at: index) {
            guard day >= floor else { break }
            result.append(day)
            index -= 1
        }
        return result.reversed()
    }

    // MARK: - Constants

    private enum Constants {
        static let daysPerWeek = 7
        static let monthsPerYear = 12
        /// Far past any day a schedule reaches.
        ///
        /// Daily from year 1 to 9999 is about 3.65 million occurrences. It is small enough that
        /// `index × maximumInterval × 12` fits easily.
        static let maximumIndex = 10_000_000
    }
}

// MARK: - Private Methods

private extension RecurrenceSchedule {
    /// How many units (days or months) one step covers.
    var unitsPerStep: Int {
        switch frequency {
        case .daily: interval
        case .weekly: interval * Constants.daysPerWeek
        case .monthly: interval
        case .yearly: interval * Constants.monthsPerYear
        case .unsupported: 1
        }
    }

    /// Steps from the start to `day`, rounded down.
    ///
    /// Exact for day-based frequencies, and at most one step too high for month-based ones (the day of the
    /// month isn't counted).
    func estimatedSteps(to day: CalendarDay) -> Int {
        let units: Int
        switch frequency {
        case .daily, .weekly, .unsupported:
            units = startDate.days(to: day)
        case .monthly, .yearly:
            units = startDate.months(to: day)
        }
        let quotient = units / unitsPerStep
        return units % unitsPerStep < 0 ? quotient - 1 : quotient
    }

    /// The smallest index (≥ 0) whose occurrence is on or after `day`.
    func firstIndex(onOrAfter day: CalendarDay) -> Int {
        guard day > startDate else { return 0 }
        var index = max(0, estimatedSteps(to: day) - 1)
        while let candidate = occurrence(at: index), candidate < day {
            index += 1
        }
        return index
    }

    /// The largest index whose occurrence is on or before `day`; nil when the start is after it.
    func lastIndex(onOrBefore day: CalendarDay) -> Int? {
        guard day >= startDate else { return nil }
        var index = max(0, estimatedSteps(to: day) + 1)
        while index > 0, occurrence(at: index).map({ $0 > day }) ?? true {
            index -= 1
        }
        return index
    }
}
