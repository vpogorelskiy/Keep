import CoreDomain
import XCTest

final class RecurrenceScheduleTests: XCTestCase {
    // MARK: - Construction

    func test_init_refusesUnsupportedFrequencyAndIntervalBelowOne() {
        XCTAssertNil(RecurrenceSchedule(frequency: RecurrenceFrequency(storedValue: "hourly"), interval: 1, startDate: day("2026-01-01")))
        XCTAssertNil(RecurrenceSchedule(frequency: .daily, interval: 0, startDate: day("2026-01-01")))
        XCTAssertNotNil(RecurrenceSchedule(frequency: .daily, interval: 1, startDate: day("2026-01-01")))
    }

    func test_init_refusesAnIntervalAboveTheMaximum() {
        for frequency in RecurrenceFrequency.supported {
            XCTAssertNil(RecurrenceSchedule(frequency: frequency, interval: 1_000, startDate: day("2026-01-01")))
            XCTAssertNil(RecurrenceSchedule(frequency: frequency, interval: .max, startDate: day("2026-01-01")))
            XCTAssertNil(RecurrenceSchedule(frequency: frequency, interval: .min, startDate: day("2026-01-01")))
        }
    }

    func test_occurrencesAfterYear9999_endTheSchedule() throws {
        let yearly = try make(.yearly, interval: 999, start: "9001-06-15")
        XCTAssertEqual(yearly.occurrence(at: 0)?.stringValue, "9001-06-15")
        XCTAssertNil(yearly.occurrence(at: 1), "year 10000 has no yyyy-MM-dd form")
        XCTAssertNil(yearly.nextOccurrence(onOrAfter: day("9001-06-16")))

        let daily = try make(.daily, interval: 1, start: "9999-12-30")
        XCTAssertEqual(days(daily.occurrences(from: day("9999-12-30"), through: day("9999-12-31"))),
                       ["9999-12-30", "9999-12-31"])
        XCTAssertNil(daily.occurrence(at: 2))
        XCTAssertEqual(days(daily.latestOccurrences(onOrBefore: day("9999-12-31"), limit: 5)),
                       ["9999-12-30", "9999-12-31"])
    }

    func test_maximumInterval_schedulesWithoutOverflow() throws {
        XCTAssertEqual(RecurrenceSchedule.maximumInterval, 999)
        let yearly = try make(.yearly, interval: 999, start: "2026-01-01")
        XCTAssertEqual(yearly.occurrence(at: 1)?.stringValue, "3025-01-01")
        XCTAssertEqual(yearly.nextOccurrence(onOrAfter: day("2026-01-02"))?.stringValue, "3025-01-01")
        XCTAssertEqual(days(yearly.latestOccurrences(onOrBefore: day("9999-12-31"), limit: 12)),
                       ["2026-01-01", "3025-01-01", "4024-01-01", "5023-01-01", "6022-01-01", "7021-01-01",
                        "8020-01-01", "9019-01-01"])
        let daily = try make(.daily, interval: 999, start: "2026-01-01")
        XCTAssertEqual(days(daily.occurrences(from: day("2026-01-01"), through: day("2031-12-31"))),
                       ["2026-01-01", "2028-09-26", "2031-06-22"])
    }

    func test_occurrence_outsideTheIndexRange_isNil() throws {
        let schedule = try make(.yearly, interval: 999, start: "2026-01-01")

        XCTAssertNil(schedule.occurrence(at: -1))
        XCTAssertNil(schedule.occurrence(at: .max))
        XCTAssertNotNil(schedule.occurrence(at: 0))
    }

    // MARK: - Intervals

    func test_daily_everyThirdDay() throws {
        let schedule = try make(.daily, interval: 3, start: "2026-01-30")

        XCTAssertEqual(days(schedule.occurrences(from: day("2026-01-30"), through: day("2026-02-08"))),
                       ["2026-01-30", "2026-02-02", "2026-02-05", "2026-02-08"])
    }

    func test_weekly_everyTwoWeeks() throws {
        let schedule = try make(.weekly, interval: 2, start: "2026-01-05")

        XCTAssertEqual(days(schedule.occurrences(from: day("2026-01-06"), through: day("2026-02-16"))),
                       ["2026-01-19", "2026-02-02", "2026-02-16"])
    }

    func test_monthly_everyTwoMonths_fromTheStartEachTime() throws {
        let schedule = try make(.monthly, interval: 2, start: "2026-01-31")

        XCTAssertEqual(days(schedule.occurrences(from: day("2026-01-01"), through: day("2026-12-31"))),
                       ["2026-01-31", "2026-03-31", "2026-05-31", "2026-07-31", "2026-09-30", "2026-11-30"])
    }

    // MARK: - Month ends and leap days

    func test_monthly_fromThe31st_clampsWithoutDrifting() throws {
        let schedule = try make(.monthly, start: "2026-01-31")

        XCTAssertEqual(days((0..<5).compactMap(schedule.occurrence(at:))),
                       ["2026-01-31", "2026-02-28", "2026-03-31", "2026-04-30", "2026-05-31"])
        XCTAssertEqual(try make(.monthly, start: "2024-01-31").occurrence(at: 1)?.stringValue, "2024-02-29")
    }

    func test_yearly_fromLeapDay_fallsOn28thInCommonYears() throws {
        let schedule = try make(.yearly, start: "2024-02-29")

        XCTAssertEqual(days((0..<5).compactMap(schedule.occurrence(at:))),
                       ["2024-02-29", "2025-02-28", "2026-02-28", "2027-02-28", "2028-02-29"])
    }

    // MARK: - Ranges and next occurrence

    func test_occurrences_stopAtTheEndDateAndStartAtTheStart() throws {
        let schedule = try make(.weekly, start: "2026-03-02", end: "2026-03-20")

        XCTAssertEqual(days(schedule.occurrences(from: day("2026-01-01"), through: day("2026-12-31"))),
                       ["2026-03-02", "2026-03-09", "2026-03-16"])
        XCTAssertEqual(schedule.occurrences(from: day("2026-03-21"), through: day("2026-12-31")), [])
        XCTAssertEqual(schedule.occurrences(from: day("2026-03-10"), through: day("2026-03-01")), [])
    }

    func test_nextOccurrence() throws {
        let schedule = try make(.monthly, start: "2026-01-31", end: "2026-04-15")

        XCTAssertEqual(schedule.nextOccurrence(onOrAfter: day("2025-06-01"))?.stringValue, "2026-01-31")
        XCTAssertEqual(schedule.nextOccurrence(onOrAfter: day("2026-01-31"))?.stringValue, "2026-01-31")
        XCTAssertEqual(schedule.nextOccurrence(onOrAfter: day("2026-02-01"))?.stringValue, "2026-02-28")
        XCTAssertEqual(schedule.nextOccurrence(onOrAfter: day("2026-03-01"))?.stringValue, "2026-03-31")
        XCTAssertNil(schedule.nextOccurrence(onOrAfter: day("2026-04-01")), "April's falls after the end date")
    }

    func test_endBeforeStart_hasNoOccurrences() throws {
        let schedule = try make(.daily, start: "2026-03-10", end: "2026-03-01")

        XCTAssertNil(schedule.nextOccurrence(onOrAfter: day("2026-01-01")))
        XCTAssertEqual(schedule.latestOccurrences(onOrBefore: day("2026-12-31"), limit: 12), [])
    }

    // MARK: - Catch-up

    func test_latest_after20MissedMonths_keepsTheLatest12() throws {
        let schedule = try make(.monthly, start: "2024-01-15")

        let latest = schedule.latestOccurrences(onOrBefore: day("2025-08-20"), limit: 12)

        XCTAssertEqual(latest.count, 12)
        XCTAssertEqual(latest.first?.stringValue, "2024-09-15")
        XCTAssertEqual(latest.last?.stringValue, "2025-08-15")
        XCTAssertEqual(latest, latest.sorted(), "oldest first")
    }

    func test_latest_respectsLowerBoundEndDateAndToday() throws {
        let schedule = try make(.daily, start: "2026-01-01", end: "2026-01-20")

        XCTAssertEqual(days(schedule.latestOccurrences(onOrBefore: day("2026-01-05"), notBefore: day("2026-01-04"), limit: 12)),
                       ["2026-01-04", "2026-01-05"])
        XCTAssertEqual(days(schedule.latestOccurrences(onOrBefore: day("2026-03-01"), limit: 2)),
                       ["2026-01-19", "2026-01-20"])
        XCTAssertEqual(schedule.latestOccurrences(onOrBefore: day("2025-12-31"), limit: 12), [])
        XCTAssertEqual(schedule.latestOccurrences(onOrBefore: day("2026-01-05"), limit: 0), [])
    }

    func test_latest_includesTodaysOccurrence_andMonthEnds() throws {
        let schedule = try make(.monthly, start: "2026-01-31")

        XCTAssertEqual(days(schedule.latestOccurrences(onOrBefore: day("2026-02-28"), limit: 12)), ["2026-01-31", "2026-02-28"])
        XCTAssertEqual(days(schedule.latestOccurrences(onOrBefore: day("2026-02-27"), limit: 12)), ["2026-01-31"])
    }

    func test_latest_matchesTheFullListForEveryFrequency() throws {
        let today = day("2027-03-01")
        for frequency in RecurrenceFrequency.supported {
            for interval in 1...3 {
                let schedule = try make(frequency, interval: interval, start: "2024-02-29")
                let all = schedule.occurrences(from: day("2024-01-01"), through: today)
                XCTAssertEqual(schedule.latestOccurrences(onOrBefore: today, limit: 5), Array(all.suffix(5)), "\(frequency) ×\(interval)")
            }
        }
    }

    // MARK: - Time zones

    func test_today_dependsOnTheTimeZoneButTheScheduleDoesNot() throws {
        let schedule = try make(.daily, start: "2026-03-07")
        // 22:30 on the 7th in New York (DST starts that night), already 12:30 on the 8th in Tokyo.
        let moment = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-03-08T03:30:00Z"))
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        var tokyo = Calendar(identifier: .gregorian)
        tokyo.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))

        XCTAssertEqual(days(schedule.latestOccurrences(onOrBefore: CalendarDay(moment, in: newYork), limit: 12)),
                       ["2026-03-07"])
        XCTAssertEqual(days(schedule.latestOccurrences(onOrBefore: CalendarDay(moment, in: tokyo), limit: 12)),
                       ["2026-03-07", "2026-03-08"])
    }
}

// MARK: - Private Methods

private extension RecurrenceScheduleTests {
    func day(_ string: String) -> CalendarDay {
        guard let day = CalendarDay(string: string) else {
            XCTFail("bad day \(string)")
            return CalendarDay(year: 2000, month: 1, day: 1) ?? CalendarDay(Date(), in: .current)
        }
        return day
    }

    func days(_ days: [CalendarDay]) -> [String] {
        days.map(\.stringValue)
    }

    func make(
        _ frequency: RecurrenceFrequency,
        interval: Int = 1,
        start: String,
        end: String? = nil
    ) throws -> RecurrenceSchedule {
        try XCTUnwrap(RecurrenceSchedule(frequency: frequency, interval: interval, startDate: day(start), endDate: end.map(day)))
    }
}
