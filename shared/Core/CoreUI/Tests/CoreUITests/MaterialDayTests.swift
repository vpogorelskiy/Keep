import XCTest
@testable import CoreUI

/// Material's pickers name a day by its UTC midnight, whatever the device's time zone.
final class MaterialDayTests: XCTestCase {
    func testMilliseconds_areTheUTCMidnightOfTheLocalDay() throws {
        for hours in [-11, 0, 13] {
            let calendar = try calendar(hoursFromGMT: hours)
            for hour in [0, 23] {
                let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: hour)))

                XCTAssertEqual(MaterialDay.milliseconds(for: date, in: calendar), Constants.firstOfMarch2026, "GMT\(hours), \(hour):00")
            }
        }
    }

    func testDate_isTheStartOfThatDayInTheCalendar() throws {
        for hours in [-11, 0, 13] {
            let calendar = try calendar(hoursFromGMT: hours)

            let date = MaterialDay.date(fromMilliseconds: Constants.firstOfMarch2026, in: calendar)

            XCTAssertEqual(date, calendar.date(from: DateComponents(year: 2026, month: 3, day: 1)), "GMT\(hours)")
        }
    }

    func testMovedDate_keepsTheTimeOfDay() throws {
        let calendar = try calendar(hoursFromGMT: 13)
        let date = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 5, hour: 18, minute: 30)))

        let moved = MaterialDay.date(date, movedToMilliseconds: Constants.firstOfMarch2026, in: calendar)

        XCTAssertEqual(moved, calendar.date(from: DateComponents(year: 2026, month: 3, day: 1, hour: 18, minute: 30)))
    }

    // MARK: - Constants

    private enum Constants {
        static let firstOfMarch2026: Int64 = 1_772_323_200_000
    }
}

// MARK: - Private Methods

private extension MaterialDayTests {
    func calendar(hoursFromGMT hours: Int) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: hours * 3600))
        return calendar
    }
}
