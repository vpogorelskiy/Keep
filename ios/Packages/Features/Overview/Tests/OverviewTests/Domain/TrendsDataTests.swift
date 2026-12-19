import CoreDomain
import CoreUI
import XCTest
@testable import Overview

/// The chart from what the store reports for a `TrendsQuery`. The store's answers are simulated from
/// transaction-level samples: flows by date, and balance changes walked back from today's balance.
final class TrendsDataTests: XCTestCase {
    // MARK: - Query

    func testQueryAsksForShownBucketsAndBalancesUpToNow() throws {
        let now = date(2026, 10, 20, hour: 12)
        let query = try XCTUnwrap(TrendsQuery(period: .month(10, year: 2026), now: now))

        XCTAssertEqual(query.bucketStarts.count, 31)
        XCTAssertEqual(query.shownBuckets.map(\.number), Array(1...20), "Oct 1…20; future days aren't read")
        let firstDay = try XCTUnwrap(query.shownBuckets.first)
        XCTAssertEqual(firstDay.start, date(2026, 10, 1, hour: 0))
        XCTAssertEqual(firstDay.end, date(2026, 10, 2, hour: 0).addingTimeInterval(-1))
        XCTAssertEqual(firstDay.balanceDate, firstDay.end)
        XCTAssertEqual(query.shownBuckets.last?.balanceDate, now, "today's balance is read now")
        XCTAssertEqual(query.closingBalanceDate, now)
        let previous = try XCTUnwrap(query.previous)
        XCTAssertEqual(previous.closingBalanceDate, previous.end)
        XCTAssertEqual(previous.start, date(2026, 9, 1, hour: 0))
        XCTAssertEqual(query.granularity, .day)
    }

    // MARK: - Month (daily running totals)

    func testMonthHasOnePointPerDayUpToToday() {
        let sut = makeOctober()

        XCTAssertEqual(sut.bucketCount, 31)
        for line in TrendLine.allCases {
            XCTAssertEqual(sut.points(for: line).count, 20, "\(line): Oct 1…20, future days are empty")
        }
    }

    func testMonthFlowsAreRunningTotals() {
        let sut = makeOctober()

        XCTAssertEqual(value(sut, .income, day: 4), 0)
        XCTAssertEqual(value(sut, .income, day: 5), 100)
        XCTAssertEqual(value(sut, .income, day: 20), 100)
        XCTAssertEqual(value(sut, .expense, day: 2), 0)
        XCTAssertEqual(value(sut, .expense, day: 3), 30)
        XCTAssertEqual(value(sut, .expense, day: 10), 50)
        XCTAssertEqual(value(sut, .cashFlow, day: 3), -30)
        XCTAssertEqual(value(sut, .cashFlow, day: 20), 50)
    }

    func testMonthBalanceIsEndOfDayBalance() {
        let sut = makeOctober()

        // Today's balance (1000) includes a future +500 on Oct 25.
        XCTAssertEqual(value(sut, .balance, day: 2), 450)
        XCTAssertEqual(value(sut, .balance, day: 3), 420)
        XCTAssertEqual(value(sut, .balance, day: 5), 520)
        XCTAssertEqual(value(sut, .balance, day: 20), 500)
    }

    func testMonthSummariesCompareWithPreviousMonth() throws {
        let sut = makeOctober()

        let income = try XCTUnwrap(sut.summary(for: .income))
        XCTAssertEqual(income.amount, 100)
        XCTAssertEqual(try XCTUnwrap(income.change), 1.0, accuracy: 0.0001)

        let expense = try XCTUnwrap(sut.summary(for: .expense))
        XCTAssertEqual(expense.amount, 50)
        XCTAssertEqual(try XCTUnwrap(expense.change), 0.25, accuracy: 0.0001)

        let cashFlow = try XCTUnwrap(sut.summary(for: .cashFlow))
        XCTAssertEqual(cashFlow.amount, 50)
        XCTAssertEqual(try XCTUnwrap(cashFlow.change), 4.0, accuracy: 0.0001)

        let balance = try XCTUnwrap(sut.summary(for: .balance))
        XCTAssertEqual(balance.amount, 500, "Closing balance of an ongoing month is today's")
        XCTAssertEqual(try XCTUnwrap(balance.change), 50.0 / 450.0, accuracy: 0.0001, "vs the balance at the end of September")
    }

    func testChangeIsNilWhenPreviousPeriodIsZero() {
        let sut = trends(
            period: .month(10, year: 2026),
            now: date(2026, 10, 20, hour: 12),
            flows: [Flow(date: date(2026, 10, 5), income: 100)],
            changes: [],
            currentBalance: 0
        )

        XCTAssertNil(sut.summary(for: .income)?.change)
        XCTAssertNil(sut.summary(for: .balance)?.change)
    }

    // MARK: - Year (monthly values)

    func testYearHasMonthlyNonCumulativePointsUpToThisMonth() {
        let sut = trends(
            period: .year(2026),
            now: date(2026, 3, 15),
            flows: [
                Flow(date: date(2025, 6, 1), income: 300),
                Flow(date: date(2026, 1, 10), income: 100),
                Flow(date: date(2026, 2, 3), income: 200),
                Flow(date: date(2026, 2, 4), expense: 50),
                Flow(date: date(2026, 3, 1), expense: 25),
            ],
            changes: [],
            currentBalance: 0
        )

        XCTAssertEqual(sut.bucketCount, 12)
        XCTAssertEqual(sut.points(for: .income).map(\.value), [100, 200, 0])
        XCTAssertEqual(sut.points(for: .expense).map(\.value), [0, 50, 25])
        XCTAssertEqual(sut.points(for: .cashFlow).map(\.value), [100, 150, -25])
        XCTAssertEqual(sut.summary(for: .income)?.amount, 300)
        XCTAssertEqual(sut.summary(for: .income)?.change ?? -1, 0, accuracy: 0.0001, "300 vs 300 in 2025")
    }

    func testYearBalanceIsTheBalanceAtEachMonthEnd() throws {
        // Today is Mar 15, 2026; the balance (1000) already includes an Apr 10 change.
        let sut = trends(
            period: .year(2026),
            now: date(2026, 3, 15),
            flows: [],
            changes: [
                Change(date: date(2026, 2, 3), delta: 200),
                Change(date: date(2026, 3, 1), delta: -25),
                Change(date: date(2026, 4, 10), delta: 50)
            ],
            currentBalance: 1000
        )

        XCTAssertEqual(sut.points(for: .balance).map(\.value), [775, 975, 950], "End of Jan, end of Feb, today")
        let balance = try XCTUnwrap(sut.summary(for: .balance))
        XCTAssertEqual(balance.amount, 950)
        XCTAssertEqual(try XCTUnwrap(balance.change), 175.0 / 775.0, accuracy: 0.0001, "vs the end of 2025")
    }

    // MARK: - Week

    func testWeekHasSevenDailyBuckets() {
        let anyDay = date(2026, 10, 14)
        let sut = trends(
            period: .week(anyDay),
            now: date(2026, 12, 1),
            flows: [],
            changes: [],
            currentBalance: 0
        )

        XCTAssertEqual(sut.bucketCount, 7)
        XCTAssertEqual(sut.points(for: .balance).count, 7)
    }

    func testWeekHasRunningTotalsAndEndOfDayBalanceUpToToday() throws {
        // Days 1–7 of the week containing Oct 14, 2026 (whatever the calendar's first weekday);
        // today is day 4 at noon.
        let weekStart = SelectedPeriod.week(date(2026, 10, 14)).dateRange().0
        let day = { (offset: Int, hour: Int) in
            Calendar.current.date(byAdding: DateComponents(day: offset, hour: hour), to: weekStart)!
        }
        let sut = trends(
            period: .week(weekStart),
            now: day(3, 12),
            flows: [
                Flow(date: day(-2, 10), expense: 40),
                Flow(date: day(0, 10), income: 100),
                Flow(date: day(0, 11), expense: 20),
                Flow(date: day(2, 10), expense: 30)
            ],
            changes: [
                Change(date: day(0, 10), delta: 100),
                Change(date: day(0, 11), delta: -20),
                Change(date: day(2, 10), delta: -30),
                Change(date: day(5, 10), delta: 500)
            ],
            currentBalance: 1000
        )

        XCTAssertEqual(sut.bucketCount, 7)
        XCTAssertEqual(sut.points(for: .income).map(\.value), [100, 100, 100, 100], "Running total; days after today are empty")
        XCTAssertEqual(sut.points(for: .expense).map(\.value), [20, 20, 50, 50])
        XCTAssertEqual(sut.points(for: .cashFlow).map(\.value), [80, 80, 50, 50])
        XCTAssertEqual(sut.points(for: .balance).map(\.value), [530, 530, 500, 500], "The day-6 change is already in today's 1000")
        XCTAssertEqual(try XCTUnwrap(sut.summary(for: .expense)?.change), 0.25, accuracy: 0.0001, "50 vs 40 last week")
        XCTAssertNil(sut.summary(for: .income)?.change, "No income last week")
    }

    // MARK: - Custom and All time

    func testCustomUpTo31DaysHasDailyRunningTotals() throws {
        let sut = trends(
            period: .custom(start: date(2026, 9, 20), end: date(2026, 10, 20)),
            now: date(2026, 12, 1),
            flows: [Flow(date: date(2026, 9, 20), expense: 10), Flow(date: date(2026, 10, 20), expense: 5)],
            changes: [],
            currentBalance: 0
        )

        XCTAssertEqual(sut.granularity, .day)
        XCTAssertEqual(sut.bucketCount, 31)
        XCTAssertEqual(sut.points(for: .expense).first?.value, 10)
        XCTAssertEqual(sut.points(for: .expense).last?.value, 15, "running total")
    }

    func testCustomOf32DaysHasMonthlyBucketsStartingWithTheRange() throws {
        let query = try XCTUnwrap(TrendsQuery(
            period: .custom(start: date(2026, 9, 20), end: date(2026, 10, 21)),
            now: date(2026, 12, 1)
        ))

        XCTAssertEqual(query.granularity, .month)
        XCTAssertEqual(query.bucketStarts, [date(2026, 9, 20, hour: 0), date(2026, 10, 1, hour: 0)])
        XCTAssertEqual(query.shownBuckets.first?.end, date(2026, 10, 1, hour: 0).addingTimeInterval(-1))
        XCTAssertEqual(query.shownBuckets.last?.end, date(2026, 10, 22, hour: 0).addingTimeInterval(-1))
    }

    func testMonthlyBucketsArePerMonthValues() {
        let sut = trends(
            period: .custom(start: date(2026, 1, 1), end: date(2026, 3, 31)),
            now: date(2026, 12, 1),
            flows: [Flow(date: date(2026, 1, 5), income: 100), Flow(date: date(2026, 3, 5), income: 30)],
            changes: [],
            currentBalance: 0
        )

        XCTAssertEqual(sut.granularity, .month)
        XCTAssertEqual(sut.points(for: .income).map(\.value), [100, 0, 30])
    }

    func testUpTo24MonthsIsMonthlyAndLongerIsYearly() throws {
        let twoYears = try XCTUnwrap(TrendsQuery(
            period: .custom(start: date(2024, 1, 1), end: date(2025, 12, 31)),
            now: date(2026, 12, 1)
        ))
        XCTAssertEqual(twoYears.granularity, .month)
        XCTAssertEqual(twoYears.bucketStarts.count, 24)

        let longer = try XCTUnwrap(TrendsQuery(
            period: .custom(start: date(2024, 1, 1), end: date(2026, 1, 1)),
            now: date(2026, 12, 1)
        ))
        XCTAssertEqual(longer.granularity, .year)
        XCTAssertEqual(longer.bucketStarts, [date(2024, 1, 1, hour: 0), date(2025, 1, 1, hour: 0), date(2026, 1, 1, hour: 0)])
    }

    func testCustomComparesWithThePrecedingRangeOfEqualLength() throws {
        let query = try XCTUnwrap(TrendsQuery(
            period: .custom(start: date(2026, 10, 1), end: date(2026, 10, 15)),
            now: date(2026, 12, 1)
        ))
        let previous = try XCTUnwrap(query.previous)

        XCTAssertEqual(previous.start, date(2026, 9, 16, hour: 0))
        XCTAssertEqual(previous.end, date(2026, 10, 1, hour: 0).addingTimeInterval(-1))
    }

    func testAllTimeRunsFromTheFirstTransactionToTodayAndHasNoComparison() throws {
        let now = date(2026, 11, 19, hour: 12)
        let sut = trends(
            period: .allTime,
            now: now,
            allTimeBounds: DateInterval(start: date(2022, 1, 3), end: date(2026, 5, 1)),
            flows: [Flow(date: date(2022, 1, 3), income: 10), Flow(date: date(2026, 5, 1), income: 20)],
            changes: [],
            currentBalance: 0
        )

        XCTAssertEqual(sut.granularity, .year)
        XCTAssertEqual(sut.bucketCount, 5, "2022…2026")
        XCTAssertEqual(sut.points(for: .income).map(\.value), [10, 0, 0, 0, 20])
        XCTAssertEqual(sut.summary(for: .income)?.amount, 30)
        XCTAssertTrue(sut.summaries.allSatisfy { $0.change == nil }, "nothing to compare with")
        let query = try XCTUnwrap(TrendsQuery(period: .allTime, now: now, allTimeBounds: DateInterval(start: date(2022, 1, 3), end: date(2026, 5, 1))))
        XCTAssertNil(query.previous)
        XCTAssertEqual(query.end, date(2026, 11, 20, hour: 0).addingTimeInterval(-1), "runs to the end of today")
    }

    func testCenturyLongCustomRangeHasYearlyBucketsWithoutListingDays() throws {
        let query = try XCTUnwrap(TrendsQuery(
            period: .custom(start: date(1900, 1, 1), end: date(2026, 12, 31)),
            now: date(2026, 12, 31)
        ))

        XCTAssertEqual(query.granularity, .year)
        XCTAssertEqual(query.bucketStarts.count, 127)
        XCTAssertEqual(query.bucketStarts.first, date(1900, 1, 1, hour: 0))
    }

    func testWeekBucketsFollowTheCalendarFirstWeekday() throws {
        var sunday = Calendar.current
        sunday.firstWeekday = 1
        var saturday = Calendar.current
        saturday.firstWeekday = 7
        let wednesday = date(2026, 10, 28)

        let sundayWeek = try XCTUnwrap(TrendsQuery(period: .containing(wednesday, kind: .week, calendar: sunday), now: wednesday, calendar: sunday))
        let saturdayWeek = try XCTUnwrap(TrendsQuery(period: .containing(wednesday, kind: .week, calendar: saturday), now: wednesday, calendar: saturday))

        XCTAssertEqual(sundayWeek.bucketStarts.first, date(2026, 10, 25, hour: 0))
        XCTAssertEqual(saturdayWeek.bucketStarts.first, date(2026, 10, 24, hour: 0))
        XCTAssertEqual(sundayWeek.bucketStarts.count, 7)
        XCTAssertEqual(saturdayWeek.previous?.start, date(2026, 10, 17, hour: 0), "the previous Saturday week")
    }

    func testAllTimeWithoutTransactionsHasNoQuery() {
        XCTAssertNil(TrendsQuery(period: .allTime, now: date(2026, 11, 19), allTimeBounds: nil))
    }
}

// MARK: - Private Methods

private extension TrendsDataTests {
    /// Income or expense of one transaction.
    struct Flow {
        let date: Date
        var income: Decimal = 0
        var expense: Decimal = 0
    }

    /// The change one transaction made to the total balance.
    struct Change {
        let date: Date
        let delta: Decimal
    }

    /// The chart for `period` with the store's answers worked out from the samples: flows summed per
    /// range, the balance at a moment being today's minus every change dated after it.
    func trends(
        period: SelectedPeriod,
        now: Date,
        allTimeBounds: DateInterval? = nil,
        flows: [Flow],
        changes: [Change],
        currentBalance: Decimal
    ) -> TrendsData {
        let query = TrendsQuery(period: period, now: now, allTimeBounds: allTimeBounds)!
        let flowTotals = { (start: Date, end: Date) -> FlowTotals in
            let inRange = flows.filter { $0.date >= start && $0.date <= end }
            return FlowTotals(income: inRange.map(\.income).reduce(0, +), expense: inRange.map(\.expense).reduce(0, +))
        }
        let balance = { (date: Date) -> Decimal in
            currentBalance - changes.filter { $0.date > date }.map(\.delta).reduce(0, +)
        }
        return TrendsData(query: query, amounts: TrendsAmounts(
            bucketFlows: query.shownBuckets.map { flowTotals($0.start, $0.end) },
            bucketBalances: query.shownBuckets.map { balance($0.balanceDate) },
            periodFlows: flowTotals(query.start, query.end),
            closingBalance: balance(query.closingBalanceDate),
            previous: query.previous.map {
                TrendsAmounts.Previous(flows: flowTotals($0.start, $0.end), closingBalance: balance($0.closingBalanceDate))
            }
        ))
    }

    /// Today is Oct 20, 2026 at noon; the balance is 1000.
    func makeOctober() -> TrendsData {
        trends(
            period: .month(10, year: 2026),
            now: date(2026, 10, 20, hour: 12),
            flows: [
                Flow(date: date(2026, 9, 15), income: 50),
                Flow(date: date(2026, 9, 20), expense: 40),
                Flow(date: date(2026, 10, 3), expense: 30),
                Flow(date: date(2026, 10, 5), income: 100),
                Flow(date: date(2026, 10, 10), expense: 20),
            ],
            changes: [
                Change(date: date(2026, 10, 3), delta: -30),
                Change(date: date(2026, 10, 5), delta: 100),
                Change(date: date(2026, 10, 10), delta: -20),
                Change(date: date(2026, 10, 25), delta: 500),
            ],
            currentBalance: 1000
        )
    }

    func value(_ trends: TrendsData, _ line: TrendLine, day: Int) -> Decimal? {
        trends.points(for: line).first { $0.bucket == day }?.value
    }

    func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 10) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }
}
