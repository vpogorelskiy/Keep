import CoreDomain
import CoreUI
import XCTest
@testable import Overview

/// Which buckets of the line chart get a label, and the label text.
final class TrendsAxisTests: XCTestCase {
    // MARK: - Days

    func testWeekLabelsStartWithTheFirstWeekday() {
        let monday = axis(.day, from: date(2026, 10, 26), count: 7, step: .day, kind: .week, firstWeekday: 2)
        XCTAssertEqual(monday.labeledBuckets.map(monday.label), ["M", "T", "W", "T", "F", "S", "S"])

        let sunday = axis(.day, from: date(2026, 10, 25), count: 7, step: .day, kind: .week, firstWeekday: 1)
        XCTAssertEqual(sunday.labeledBuckets.map(sunday.label), ["S", "M", "T", "W", "T", "F", "S"])
    }

    func testDailyCustomLabelsAreDaysOfTheMonthFromTheBucketStarts() {
        let sut = axis(.day, from: date(2026, 9, 28), count: 7, step: .day, kind: .custom)
        XCTAssertEqual(sut.labeledBuckets.map(sut.label), ["28", "29", "30", "1", "2", "3", "4"])
    }

    func testMonthOfDaysLabelsEveryWeekAndTheLastDay() {
        let sut = axis(.day, from: date(2026, 10, 1), count: 31, step: .day, kind: .month)
        XCTAssertEqual(sut.labeledBuckets, [1, 8, 15, 22, 31], "29 would crowd 31")
    }

    // MARK: - Months

    func testUpToTwelveMonthsAreLetters() {
        let sut = axis(.month, from: date(2026, 1, 1), count: 12, step: .month, kind: .year)
        XCTAssertEqual(sut.labeledBuckets.count, 12)
        XCTAssertEqual(sut.label(for: 1), "J")
        XCTAssertEqual(sut.label(for: 12), "D")
    }

    func testMoreThanTwelveMonthsAreSpacedAndCarryTheYear() {
        let thirteen = axis(.month, from: date(2025, 1, 1), count: 13, step: .month, kind: .custom)
        XCTAssertEqual(thirteen.labeledBuckets, [1, 4, 7, 10, 13])
        XCTAssertEqual(thirteen.label(for: 1), "Jan 25")
        XCTAssertEqual(thirteen.label(for: 13), "Jan 26")

        let twentyFour = axis(.month, from: date(2025, 1, 1), count: 24, step: .month, kind: .custom)
        XCTAssertEqual(twentyFour.labeledBuckets, [1, 5, 9, 13, 17, 24], "the last bucket is always labeled; 21 would crowd it")
    }

    // MARK: - Years

    func testUpToSixYearsAreAllLabeled() {
        let sut = axis(.year, from: date(2021, 1, 1), count: 6, step: .year, kind: .allTime)
        XCTAssertEqual(sut.labeledBuckets.map(sut.label), ["2021", "2022", "2023", "2024", "2025", "2026"])
    }

    func testMoreYearsAreSpacedAndEndWithTheLast() {
        let sut = axis(.year, from: date(2017, 1, 1), count: 10, step: .year, kind: .allTime)
        XCTAssertEqual(sut.labeledBuckets, [1, 3, 5, 7, 10])
        XCTAssertEqual(sut.label(for: 10), "2026")
    }

    func testOutOfRangeBucketHasNoLabel() {
        let sut = axis(.year, from: date(2021, 1, 1), count: 2, step: .year, kind: .allTime)
        XCTAssertEqual(sut.label(for: 3), "")
        XCTAssertTrue(axis(.day, from: date(2021, 1, 1), count: 0, step: .day, kind: .custom).labeledBuckets.isEmpty)
    }
}

// MARK: - Private Methods

private extension TrendsAxisTests {
    func axis(
        _ granularity: TrendsGranularity,
        from start: Date,
        count: Int,
        step: Calendar.Component,
        kind: DatePeriod,
        firstWeekday: Int = 2
    ) -> TrendsAxis {
        let calendar = calendar(firstWeekday: firstWeekday)
        let starts = (0..<count).map { calendar.date(byAdding: step, value: $0, to: start)! }
        return TrendsAxis(granularity: granularity, bucketStarts: starts, periodKind: kind, calendar: calendar)
    }

    func calendar(firstWeekday: Int = 2) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar().date(from: DateComponents(year: year, month: month, day: day))!
    }
}
