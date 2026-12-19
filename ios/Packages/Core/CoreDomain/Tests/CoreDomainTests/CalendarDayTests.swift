import CoreDomain
import XCTest

final class CalendarDayTests: XCTestCase {
    // MARK: - Parsing

    func test_string_roundTrips() throws {
        let day = try XCTUnwrap(CalendarDay(string: "2026-02-28"))

        XCTAssertEqual(day.year, 2026)
        XCTAssertEqual(day.month, 2)
        XCTAssertEqual(day.day, 28)
        XCTAssertEqual(day.stringValue, "2026-02-28")
        XCTAssertEqual(CalendarDay(year: 7, month: 3, day: 4)?.stringValue, "0007-03-04")
    }

    func test_string_rejectsAnythingButValidYYYYMMDD() {
        for invalid in ["2026-02-29", "2026-13-01", "2026-00-10", "2026-1-01", "26-01-01", "2026-01-01T00:00",
                        "2026/01/01", "", "2026-01-0x", "+2026-01-01", "2026-04-31"] {
            XCTAssertNil(CalendarDay(string: invalid), invalid)
        }
        XCTAssertNotNil(CalendarDay(string: "2024-02-29"), "leap day")
    }

    func test_codable_usesTheStringForm() throws {
        let day = try XCTUnwrap(CalendarDay(string: "2026-11-16"))

        let data = try JSONEncoder().encode([day])

        XCTAssertEqual(String(bytes: data, encoding: .utf8), "[\"2026-11-16\"]")
        XCTAssertEqual(try JSONDecoder().decode([CalendarDay].self, from: data), [day])
        XCTAssertThrowsError(try JSONDecoder().decode([CalendarDay].self, from: Data("[\"2026-02-30\"]".utf8)))
    }

    // MARK: - Arithmetic

    func test_addingDays_crossesMonthsYearsAndLeapDays() throws {
        let day = try XCTUnwrap(CalendarDay(string: "2024-02-28"))

        XCTAssertEqual(day.adding(days: 1).stringValue, "2024-02-29")
        XCTAssertEqual(day.adding(days: 2).stringValue, "2024-03-01")
        XCTAssertEqual(day.adding(days: 366).stringValue, "2025-02-28")
        XCTAssertEqual(day.adding(days: -59).stringValue, "2023-12-31")
        XCTAssertEqual(day.days(to: day.adding(days: 1_000)), 1_000)
    }

    func test_addingDays_matchesFoundationOverCenturies() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let start = try XCTUnwrap(CalendarDay(string: "1899-12-25"))
        let startDate = start.startDate(in: calendar)
        for offset in stride(from: 0, to: 80_000, by: 97) {
            let expected = CalendarDay(try XCTUnwrap(calendar.date(byAdding: .day, value: offset, to: startDate)), in: calendar)
            XCTAssertEqual(start.adding(days: offset), expected, "offset \(offset)")
        }
    }

    func test_addingMonths_clampsToTheMonthsLastDay() throws {
        let day = try XCTUnwrap(CalendarDay(string: "2026-01-31"))

        XCTAssertEqual(day.adding(months: 1).stringValue, "2026-02-28")
        XCTAssertEqual(day.adding(months: 2).stringValue, "2026-03-31")
        XCTAssertEqual(day.adding(months: 3).stringValue, "2026-04-30")
        XCTAssertEqual(day.adding(months: 12).stringValue, "2027-01-31")
        XCTAssertEqual(day.adding(months: -2).stringValue, "2025-11-30")
        XCTAssertEqual(try XCTUnwrap(CalendarDay(string: "2024-01-31")).adding(months: 1).stringValue, "2024-02-29")
    }

    func test_comparable_ordersByDate() throws {
        let days = try ["2026-02-01", "2025-12-31", "2026-01-15"].map { try XCTUnwrap(CalendarDay(string: $0)) }

        XCTAssertEqual(days.sorted().map(\.stringValue), ["2025-12-31", "2026-01-15", "2026-02-01"])
    }

    // MARK: - Dates and time zones

    func test_fromDate_usesTheCalendarsTimeZone() throws {
        // 2026-11-16 23:30 in New York is already the 17th in Berlin and in UTC.
        let moment = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-17T04:30:00Z"))

        XCTAssertEqual(CalendarDay(moment, in: try calendar("America/New_York")).stringValue, "2026-11-16")
        XCTAssertEqual(CalendarDay(moment, in: try calendar("Europe/Berlin")).stringValue, "2026-11-17")
    }

    func test_fromDate_ignoresANonGregorianCalendar() throws {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let moment = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-16T12:00:00Z"))

        XCTAssertEqual(CalendarDay(moment, in: buddhist).stringValue, "2026-11-16")
    }

    func test_startDate_onDSTChanges() throws {
        let newYork = try calendar("America/New_York")
        let formatter = ISO8601DateFormatter()

        // Spring forward at 2:00: midnight is still EST (UTC-5). Fall back at 2:00: midnight is EDT (UTC-4).
        XCTAssertEqual(try XCTUnwrap(CalendarDay(string: "2026-03-08")).startDate(in: newYork), formatter.date(from: "2026-03-08T05:00:00Z"))
        XCTAssertEqual(try XCTUnwrap(CalendarDay(string: "2026-11-01")).startDate(in: newYork), formatter.date(from: "2026-11-01T04:00:00Z"))
    }

    func test_startDate_roundTripsEveryDayInDSTZones() throws {
        // Santiago and Lord Howe change at midnight or by half an hour; Apia skipped a whole day (2011-12-30).
        for zone in ["America/New_York", "America/Santiago", "Australia/Lord_Howe", "Pacific/Apia", "Europe/London"] {
            let calendar = try calendar(zone)
            var day = try XCTUnwrap(CalendarDay(string: "2025-01-01"))
            for _ in 0..<800 {
                XCTAssertEqual(CalendarDay(day.startDate(in: calendar), in: calendar), day, "\(zone) \(day)")
                day = day.adding(days: 1)
            }
        }
    }
}

// MARK: - Private Methods

private extension CalendarDayTests {
    func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: identifier))
        return calendar
    }
}
