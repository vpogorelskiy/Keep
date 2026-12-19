import CoreDomain
import CoreUtilities
import Foundation

/// One of the four lines on the Overview line chart.
public enum TrendLine: String, CaseIterable, Identifiable, Hashable, Sendable {
    case income
    case expense
    case cashFlow
    /// Total balance of the accounts included in the total.
    case balance

    // MARK: - Public Variables

    public var id: String { rawValue }
}

/// Income and expense over a stretch of time, in the default currency. Expense is a positive magnitude.
public struct FlowTotals: Equatable, Sendable {
    // MARK: - Public Variables

    public static let zero = FlowTotals()

    public let income: Decimal
    public let expense: Decimal

    // MARK: - Constructors

    public init(
        income: Decimal = 0,
        expense: Decimal = 0
    ) {
        self.income = income
        self.expense = expense
    }
}

/// How long a line chart bucket is.
public enum TrendsGranularity: Equatable, Sendable {
    case day
    case month
    case year

    // MARK: - Public Variables

    /// Daily buckets are running totals from the period start; monthly and yearly ones per-period.
    public var isCumulative: Bool {
        self == .day
    }

    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .month: .month
        case .year: .year
        }
    }
}

/// What the line chart reads from the store for a period.
///
/// Income and expense over each bucket up to `now` and over the period and the previous one, and the total
/// balance at the end of each of them.
///
/// Granularity follows the period: a year has one bucket per month, a month or week one per day.
/// Custom and All time pick by length: days up to 31 days, months up to 24 months, years beyond. The
/// first bucket starts with the period, the others on calendar boundaries. Buckets that start after
/// `now` have no point, so the store isn't asked about them.
public struct TrendsQuery: Equatable {
    public struct Bucket: Equatable {
        // MARK: - Public Variables

        /// 1-based position in the period.
        public let number: Int
        public let start: Date
        /// The bucket's last moment: a second before the next bucket, or the period's end.
        public let end: Date
        /// When its balance is read: its end, or `now` if earlier.
        public let balanceDate: Date
    }

    /// A stretch of time compared with the period.
    public struct Comparison: Equatable {
        // MARK: - Public Variables

        public let start: Date
        public let end: Date
        /// Its closing balance is read here: its end, or `now` if earlier.
        public let closingBalanceDate: Date
    }

    // MARK: - Public Variables

    public let period: SelectedPeriod
    public let granularity: TrendsGranularity
    /// Start of every bucket in the period, including future ones.
    public let bucketStarts: [Date]
    /// The buckets that start no later than `now`, in order.
    public let shownBuckets: [Bucket]
    public let start: Date
    public let end: Date
    /// The previous period of the same length; `nil` for All time, which has nothing to compare with.
    public let previous: Comparison?
    /// The period's closing balance is read here: its end, or `now` if earlier.
    public let closingBalanceDate: Date

    // MARK: - Constructors

    /// `nil` for All time without transactions (`allTimeBounds` is `nil`): there is nothing to chart.
    public init?(
        period: SelectedPeriod,
        now: Date,
        allTimeBounds: DateInterval? = nil,
        calendar: Calendar = .current
    ) {
        guard let range = period.resolvedRange(allTimeBounds: allTimeBounds, now: now, calendar: calendar) else {
            return nil
        }
        let (start, end) = range
        let granularity = Self.granularity(of: period, start: start, end: end, calendar: calendar)
        let bucketStarts = Self.bucketStarts(from: start, to: end, step: granularity.component, calendar: calendar)
        self.period = period
        self.granularity = granularity
        self.bucketStarts = bucketStarts
        self.shownBuckets = bucketStarts.enumerated()
            .filter { $0.element <= now }
            .map { index, bucketStart in
                let bucketEnd = index + 1 < bucketStarts.count
                    ? bucketStarts[index + 1].addingTimeInterval(-1)
                    : end
                return Bucket(number: index + 1, start: bucketStart, end: bucketEnd, balanceDate: min(bucketEnd, now))
            }
        self.start = start
        self.end = end
        self.closingBalanceDate = min(end, now)
        if period == .allTime {
            self.previous = nil
        } else {
            let (previousStart, previousEnd) = period.shifted(by: -1, calendar: calendar).dateRange(calendar: calendar)
            self.previous = Comparison(start: previousStart, end: previousEnd, closingBalanceDate: min(previousEnd, now))
        }
    }

    // MARK: - Constants

    private enum Constants {
        static let maxDailyBuckets = 31
        static let maxMonthlyBuckets = 24
    }
}

/// The store's answers to a `TrendsQuery`, in the default currency.
public struct TrendsAmounts: Equatable {
    /// The previous period's flows and closing balance, read together for `TrendsQuery.previous`.
    public struct Previous: Equatable {
        // MARK: - Public Variables

        public let flows: FlowTotals
        public let closingBalance: Decimal

        // MARK: - Constructors

        public init(
            flows: FlowTotals,
            closingBalance: Decimal
        ) {
            self.flows = flows
            self.closingBalance = closingBalance
        }
    }

    // MARK: - Public Variables

    /// Income and expense of each of `TrendsQuery.shownBuckets`, in order.
    public let bucketFlows: [FlowTotals]
    /// The total balance at each shown bucket's `balanceDate`, in order.
    public let bucketBalances: [Decimal]
    public let periodFlows: FlowTotals
    public let closingBalance: Decimal
    /// `nil` when the period has no previous one to compare with (All time).
    public let previous: Previous?

    // MARK: - Constructors

    public init(
        bucketFlows: [FlowTotals],
        bucketBalances: [Decimal],
        periodFlows: FlowTotals,
        closingBalance: Decimal,
        previous: Previous?
    ) {
        self.bucketFlows = bucketFlows
        self.bucketBalances = bucketBalances
        self.periodFlows = periodFlows
        self.closingBalance = closingBalance
        self.previous = previous
    }
}

/// Points and Trends rows for the Overview line chart.
///
/// Granularity follows the period (see `TrendsQuery`). Buckets that start after `now` have no point.
/// With daily buckets Income, Expense and Cash flow are running totals from the period start; with
/// monthly or yearly buckets they are per-bucket values. Balance is always the balance at the end of
/// the bucket (or `now`, if earlier).
public struct TrendsData: Equatable {
    public struct Point: Equatable, Identifiable {
        // MARK: - Public Variables

        /// 1-based bucket number: its position in the period.
        public let bucket: Int
        public let value: Decimal

        public var id: Int { bucket }
    }

    public struct Summary: Equatable, Identifiable {
        // MARK: - Public Variables

        public let line: TrendLine
        /// The period amount: a total for flows, the closing balance for Balance.
        public let amount: Decimal
        /// Relative change against the previous period of the same length; `nil` when the
        /// previous amount is zero or there is no previous period (All time).
        public let change: Double?

        public var id: TrendLine { line }
    }

    // MARK: - Public Variables

    public static let empty = TrendsData(granularity: .day, bucketStarts: [], series: [:], summaries: [])

    public let granularity: TrendsGranularity
    /// Start of every bucket in the period, including future ones.
    public let bucketStarts: [Date]
    public let series: [TrendLine: [Point]]
    /// One per line, in `TrendLine.allCases` order.
    public let summaries: [Summary]

    public var bucketCount: Int { bucketStarts.count }

    // MARK: - Constructors

    public init(
        query: TrendsQuery,
        amounts: TrendsAmounts
    ) {
        self.init(
            granularity: query.granularity,
            bucketStarts: query.bucketStarts,
            series: Self.series(query: query, amounts: amounts),
            summaries: Self.summaries(amounts: amounts)
        )
    }

    private init(
        granularity: TrendsGranularity,
        bucketStarts: [Date],
        series: [TrendLine: [Point]],
        summaries: [Summary]
    ) {
        self.granularity = granularity
        self.bucketStarts = bucketStarts
        self.series = series
        self.summaries = summaries
    }

    // MARK: - Public Methods

    public func points(for line: TrendLine) -> [Point] {
        series[line] ?? []
    }

    public func summary(for line: TrendLine) -> Summary? {
        summaries.first { $0.line == line }
    }

    /// `(current − previous) / |previous|`, so a smaller loss reads as an improvement.
    static func change(_ current: Decimal, from previous: Decimal?) -> Double? {
        guard let previous, previous != 0 else { return nil }
        return ((current - previous) / abs(previous)).doubleValue
    }
}

// MARK: - Private Methods

private extension TrendsData {
    static func series(
        query: TrendsQuery,
        amounts: TrendsAmounts
    ) -> [TrendLine: [Point]] {
        let isCumulative = query.granularity.isCumulative
        var series: [TrendLine: [Point]] = [:]
        var income: Decimal = 0
        var expense: Decimal = 0
        for (bucket, (flows, balance)) in zip(query.shownBuckets, zip(amounts.bucketFlows, amounts.bucketBalances)) {
            income = isCumulative ? income + flows.income : flows.income
            expense = isCumulative ? expense + flows.expense : flows.expense
            series[.income, default: []].append(Point(bucket: bucket.number, value: income))
            series[.expense, default: []].append(Point(bucket: bucket.number, value: expense))
            series[.cashFlow, default: []].append(Point(bucket: bucket.number, value: income - expense))
            series[.balance, default: []].append(Point(bucket: bucket.number, value: balance))
        }
        return series
    }

    static func summaries(amounts: TrendsAmounts) -> [Summary] {
        let current = amounts.periodFlows
        let previous = amounts.previous?.flows
        let currentCashFlow = current.income - current.expense
        let previousCashFlow = previous.map { $0.income - $0.expense }
        let closingBalance = amounts.closingBalance

        return [
            Summary(line: .income, amount: current.income, change: change(current.income, from: previous?.income)),
            Summary(line: .expense, amount: current.expense, change: change(current.expense, from: previous?.expense)),
            Summary(line: .cashFlow, amount: currentCashFlow, change: change(currentCashFlow, from: previousCashFlow)),
            Summary(line: .balance, amount: closingBalance, change: change(closingBalance, from: amounts.previous?.closingBalance))
        ]
    }
}

// MARK: - Private Methods

private extension TrendsQuery {
    /// Days for a week or a month, months for a year; Custom and All time by length.
    static func granularity(
        of period: SelectedPeriod,
        start: Date,
        end: Date,
        calendar: Calendar
    ) -> TrendsGranularity {
        switch period.kind {
        case .day, .week, .month:
            return .day
        case .year:
            return .month
        case .custom, .allTime:
            // Counted from the two dates, not by listing buckets: a range can span centuries.
            let firstDay = calendar.startOfDay(for: start)
            let lastDay = calendar.startOfDay(for: end)
            let days = (calendar.dateComponents([.day], from: firstDay, to: lastDay).day ?? 0) + 1
            if days <= Constants.maxDailyBuckets {
                return .day
            }
            let firstMonth = calendar.dateInterval(of: .month, for: start)?.start ?? firstDay
            let lastMonth = calendar.dateInterval(of: .month, for: end)?.start ?? lastDay
            let months = (calendar.dateComponents([.month], from: firstMonth, to: lastMonth).month ?? 0) + 1
            return months <= Constants.maxMonthlyBuckets ? .month : .year
        }
    }

    /// `start`, then every start of a `step` (day, month, year) up to `end`.
    static func bucketStarts(
        from start: Date,
        to end: Date,
        step: Calendar.Component,
        calendar: Calendar
    ) -> [Date] {
        var starts: [Date] = [start]
        var cursor = calendar.dateInterval(of: step, for: start)?.end
        while let next = cursor, next <= end {
            starts.append(next)
            cursor = calendar.date(byAdding: step, value: 1, to: next)
        }
        return starts
    }
}
