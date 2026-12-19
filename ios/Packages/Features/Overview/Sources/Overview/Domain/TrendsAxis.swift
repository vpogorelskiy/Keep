import CoreDomain
import Foundation

/// The line chart's X axis: which buckets get a label and what it says, read from the buckets' starts.
///
/// Labels: weekday letters for a week, the day of the month for other daily buckets, month letters
/// for up to a year of months, "Jan 25" beyond that, and years. Long ranges label about six buckets,
/// always including the first and the last.
struct TrendsAxis {
    // MARK: - Public Variables

    let granularity: TrendsGranularity
    let bucketStarts: [Date]
    /// Week labels its days by weekday.
    let periodKind: DatePeriod
    /// Reads the components of the bucket starts; its locale names weekdays and months.
    let calendar: Calendar

    /// 1-based numbers of the buckets that get a label.
    var labeledBuckets: [Int] {
        let count = bucketStarts.count
        guard count > 0 else { return [] }
        switch granularity {
        case .day where count > Constants.daysPerWeek:
            // 1, 8, 15, 22 and the last day, as in the mockup.
            return Self.stride(count: count, step: Constants.daysPerWeek, minimumGap: Constants.minimumDayGap)
        case .month where count > Constants.monthsPerYear, .year where count > Constants.maxWideLabels:
            // Labels with a year are wider: about six fit.
            let step = Int((Double(count) / Double(Constants.maxWideLabels)).rounded(.up))
            return Self.stride(count: count, step: step, minimumGap: step)
        case .day, .month, .year:
            return Array(1...count)
        }
    }

    // MARK: - Public Methods

    /// The label of 1-based `bucket`, or "" outside the axis.
    func label(for bucket: Int) -> String {
        guard bucketStarts.indices.contains(bucket - 1) else { return "" }
        let start = bucketStarts[bucket - 1]
        switch granularity {
        case .day where periodKind == .week:
            return Self.symbol(calendar.component(.weekday, from: start), in: calendar.veryShortStandaloneWeekdaySymbols)
        case .day:
            return String(calendar.component(.day, from: start))
        case .month where bucketStarts.count <= Constants.monthsPerYear:
            return Self.symbol(calendar.component(.month, from: start), in: calendar.veryShortStandaloneMonthSymbols)
        case .month:
            return start.formatted(formatStyle.month(.abbreviated).year(.twoDigits))
        case .year:
            return start.formatted(formatStyle.year())
        }
    }

    // MARK: - Private Variables

    private var formatStyle: Date.FormatStyle {
        Date.FormatStyle(
            date: .omitted,
            time: .omitted,
            locale: calendar.locale ?? .current,
            calendar: calendar,
            timeZone: calendar.timeZone
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let daysPerWeek = 7
        static let monthsPerYear = 12
        static let maxWideLabels = 6
        /// Drop the last weekly label when it would crowd the month's last day.
        static let minimumDayGap = 4
    }
}

// MARK: - Private Methods

private extension TrendsAxis {
    /// 1, 1 + step, … and `count`; the label before `count` goes when it's closer than `minimumGap`.
    static func stride(
        count: Int,
        step: Int,
        minimumGap: Int
    ) -> [Int] {
        var values = Array(Swift.stride(from: 1, to: count, by: step))
        if let last = values.last, last > 1, count - last < minimumGap {
            values.removeLast()
        }
        return values + [count]
    }

    /// `symbols[number - 1]`, or "" when the calendar has no such symbol.
    static func symbol(_ number: Int, in symbols: [String]) -> String {
        symbols.indices.contains(number - 1) ? symbols[number - 1] : ""
    }
}
