import Combine
@testable import CoreUI
import CoreDomain
import Observation
import XCTest

@MainActor
final class DateSwitcherViewModelTests: XCTestCase {
    private var changes: PassthroughSubject<Void, Never>!
    private var calendarChanges: PassthroughSubject<Void, Never>!
    private var calendar: Calendar!
    private var prefix: String!

    override func setUp() {
        super.setUp()
        changes = PassthroughSubject()
        calendarChanges = PassthroughSubject()
        calendar = Self.calendar(firstWeekday: 2)
        prefix = "a"
    }

    override func tearDown() {
        super.tearDown()
    }

    // MARK: - Formatting

    func testDayUsesDayFormatter() {
        let sut = makeSUT(period: .day(Self.now))
        XCTAssertEqual(sut.formattedDate, "a-30.10")
    }

    func testMonthUsesMonthFormatter() {
        let sut = makeSUT(period: .month(10, year: 2026))
        XCTAssertEqual(sut.formattedDate, "a-10/2026")
    }

    func testYearIsPlainNumber() {
        let sut = makeSUT(period: .year(2026))
        XCTAssertEqual(sut.formattedDate, "2026")
    }

    func testWeekShowsItsFirstAndLastDayInTheDayFormat() {
        // Friday 30 October 2026; weeks start on Monday.
        let sut = makeSUT(period: .week(Self.now))
        XCTAssertEqual(sut.formattedDate, "a-26.10 – a-01.11")
        XCTAssertEqual(sut.accessibilityTitle, "from a-26.10 to a-01.11")
    }

    func testCustomRangeShowsItsDays() {
        let sut = makeSUT(period: .custom(start: day(2026, 10, 1), end: day(2026, 10, 15)))
        XCTAssertEqual(sut.formattedDate, "a-01.10 – a-15.10")
    }

    func testOneDayCustomRangeShowsASingleDate() {
        let sut = makeSUT(period: .custom(start: day(2026, 10, 1), end: day(2026, 10, 1)))
        XCTAssertEqual(sut.formattedDate, "a-01.10")
        XCTAssertEqual(sut.accessibilityTitle, "a-01.10")
    }

    func testAllTimeWithoutTransactionsReadsAllTime() {
        let sut = makeSUT(period: .allTime)
        XCTAssertEqual(sut.formattedDate, "All time")
    }

    func testAllTimeRunsFromTheEarliestToTheLaterOfTodayAndTheLatest() {
        let sut = makeSUT(period: .allTime)

        sut.allTimeBounds = DateInterval(start: day(2022, 1, 3), end: day(2026, 5, 1))
        XCTAssertEqual(sut.formattedDate, "a-03.01 – a-30.10", "ends today: the latest transaction is older")

        sut.allTimeBounds = DateInterval(start: day(2022, 1, 3), end: day(2026, 12, 24))
        XCTAssertEqual(sut.formattedDate, "a-03.01 – a-24.12", "ends with a transaction dated after today")
    }

    func testRebuildsTitleWhenFormatChanges() {
        let sut = makeSUT(period: .day(Self.now))

        prefix = "b"
        changes.send()

        waitUntilTitle(sut, is: "b-30.10")
    }

    // MARK: - Ranges

    func testWeekRangeFollowsTheFirstWeekday() {
        let monday = SelectedPeriod.week(Self.now).dateRange(calendar: Self.calendar(firstWeekday: 2))
        let sunday = SelectedPeriod.week(Self.now).dateRange(calendar: Self.calendar(firstWeekday: 1))
        let saturday = SelectedPeriod.week(Self.now).dateRange(calendar: Self.calendar(firstWeekday: 7))

        XCTAssertEqual(monday.0, day(2026, 10, 26))
        XCTAssertEqual(sunday.0, day(2026, 10, 25))
        XCTAssertEqual(saturday.0, day(2026, 10, 24))
        XCTAssertEqual(monday.1, day(2026, 11, 2).addingTimeInterval(-1))
    }

    func testOneDayCustomRangeCoversTheWholeDay() {
        let (start, end) = SelectedPeriod.custom(start: day(2026, 10, 1), end: day(2026, 10, 1)).dateRange(calendar: calendar)
        XCTAssertEqual(start, day(2026, 10, 1))
        XCTAssertEqual(end, day(2026, 10, 2).addingTimeInterval(-1))
    }

    func testAllTimeDateRangeCoversEverything() {
        let (start, end) = SelectedPeriod.allTime.dateRange(calendar: calendar)
        XCTAssertEqual(start, .distantPast)
        XCTAssertEqual(end, .distantFuture)
    }

    func testResolvedAllTimeIsNilWithoutBounds() {
        XCTAssertNil(SelectedPeriod.allTime.resolvedRange(allTimeBounds: nil, now: Self.now, calendar: calendar))
    }

    // MARK: - Navigation

    func testNavigatingWeekMovesBySevenDays() {
        let sut = makeSUT(period: .week(Self.now))

        sut.navigateDate(direction: -1)

        let (start, end) = sut.selectedPeriod.dateRange(calendar: calendar)
        XCTAssertEqual(start, day(2026, 10, 19))
        XCTAssertEqual(end, day(2026, 10, 26).addingTimeInterval(-1))
    }

    func testShiftedMonthCrossesYearBoundary() {
        XCTAssertEqual(SelectedPeriod.month(1, year: 2026).shifted(by: -1), .month(12, year: 2025))
        XCTAssertEqual(SelectedPeriod.month(12, year: 2026).shifted(by: 1), .month(1, year: 2027))
        XCTAssertEqual(SelectedPeriod.year(2026).shifted(by: -1), .year(2025))
    }

    func testShiftedCustomIsThePrecedingRangeOfEqualLength() {
        let period = SelectedPeriod.custom(start: day(2026, 10, 1), end: day(2026, 10, 15))
        XCTAssertEqual(
            period.shifted(by: -1, calendar: calendar),
            .custom(start: day(2026, 9, 16), end: day(2026, 9, 30))
        )
    }

    func testCustomAndAllTimeHaveNoArrowsAndIgnoreNavigation() {
        let custom = SelectedPeriod.custom(start: day(2026, 10, 1), end: day(2026, 10, 15))
        let sut = makeSUT(period: custom)
        XCTAssertFalse(sut.showsArrows)

        sut.navigateDate(direction: -1)
        XCTAssertEqual(sut.selectedPeriod, custom)

        sut.selectPeriodType(.allTime)
        XCTAssertEqual(sut.selectedPeriod, .allTime)
        XCTAssertFalse(sut.showsArrows)
        XCTAssertEqual(SelectedPeriod.allTime.shifted(by: -1), .allTime)
    }

    func testSelectWeekPeriodTypePicksCurrentWeek() {
        let sut = makeSUT(period: .month(10, year: 2026))

        sut.selectPeriodType(.week)

        XCTAssertEqual(sut.currentPeriodType, .week)
        XCTAssertEqual(sut.selectedPeriod, .week(day(2026, 10, 26)))
        XCTAssertTrue(sut.showsArrows)
    }

    func testAvailablePeriodsDefaultToDayMonthYear() {
        XCTAssertEqual(makeSUT(period: .day(Self.now)).availablePeriods, [.day, .month, .year])
    }

    // MARK: - Custom

    func testChoosingCustomOpensThePopoverAndKeepsThePeriod() {
        let sut = makeSUT(period: .month(10, year: 2026))

        sut.selectPeriodType(.custom)

        XCTAssertTrue(sut.isCustomPickerPresented)
        XCTAssertEqual(sut.selectedPeriod, .month(10, year: 2026))
    }

    func testCustomPickersOpenOnTheDisplayedPeriodTheFirstTime() {
        let sut = makeSUT(period: .month(10, year: 2026))
        let range = sut.customPickerInitialRange
        XCTAssertEqual(range.start, day(2026, 10, 1))
        XCTAssertEqual(range.end, day(2026, 10, 31))
    }

    func testCustomPickersOpenOnTheCurrentCustomRange() {
        let sut = makeSUT(period: .custom(start: day(2026, 3, 2), end: day(2026, 3, 9)))
        let range = sut.customPickerInitialRange
        XCTAssertEqual(range.start, day(2026, 3, 2))
        XCTAssertEqual(range.end, day(2026, 3, 9))
    }

    func testCustomPickersOpenOnTodayForAllTimeWithoutTransactions() {
        let sut = makeSUT(period: .allTime)
        let range = sut.customPickerInitialRange
        XCTAssertEqual(range.start, day(2026, 10, 30))
        XCTAssertEqual(range.end, day(2026, 10, 30))
    }

    func testSelectCustomAppliesWholeDaysAndClosesThePopover() {
        let sut = makeSUT(period: .month(10, year: 2026))
        sut.selectPeriodType(.custom)

        sut.selectCustom(start: day(2026, 10, 1).addingTimeInterval(3600), end: day(2026, 10, 15).addingTimeInterval(7200))

        XCTAssertEqual(sut.selectedPeriod, .custom(start: day(2026, 10, 1), end: day(2026, 10, 15)))
        XCTAssertFalse(sut.isCustomPickerPresented)
    }

    func testSelectCustomSwapsAStartAfterTheEnd() {
        let sut = makeSUT(period: .month(10, year: 2026))

        sut.selectCustom(start: day(2026, 10, 15), end: day(2026, 10, 1))

        XCTAssertEqual(sut.selectedPeriod, .custom(start: day(2026, 10, 1), end: day(2026, 10, 15)))
    }

    // MARK: - First Day of Week

    func testCurrentWeekStaysCurrentWhenTheFirstWeekdayChanges() {
        // Sunday 1 November 2026: the Monday week runs 26 Oct – 1 Nov, the Sunday week 1 – 7 Nov.
        let sunday = day(2026, 11, 1).addingTimeInterval(12 * 3600)
        let sut = makeSUT(period: .week(day(2026, 10, 26)), now: sunday)

        calendar = Self.calendar(firstWeekday: 1)
        calendarChanges.send()

        waitUntilTitle(sut, is: "a-01.11 – a-07.11")
        XCTAssertEqual(sut.selectedPeriod, .week(day(2026, 11, 1)))
    }

    func testAnotherWeekMovesToTheWeekAroundItsMiddle() {
        let sut = makeSUT(period: .week(day(2026, 10, 5)))

        calendar = Self.calendar(firstWeekday: 1)
        calendarChanges.send()

        waitUntilTitle(sut, is: "a-04.10 – a-10.10")
        XCTAssertEqual(sut.selectedPeriod, .week(day(2026, 10, 4)))
    }

    func testFirstWeekdayChangeKeepsOtherPeriods() {
        let sut = makeSUT(period: .month(10, year: 2026))

        calendar = Self.calendar(firstWeekday: 1)
        calendarChanges.send()

        waitUntilTitle(sut, is: "a-10/2026")
        XCTAssertEqual(sut.selectedPeriod, .month(10, year: 2026))
    }

    // MARK: - Helpers

    /// Friday 30 October 2026, noon.
    private static let now = calendar(firstWeekday: 2).date(from: DateComponents(year: 2026, month: 10, day: 30, hour: 12))!
}

// MARK: - Private Methods

private extension DateSwitcherViewModelTests {
    static func calendar(firstWeekday: Int) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    func waitUntilTitle(_ sut: DateSwitcherViewModel, is title: String) {
        let rebuilt = expectation(description: "title \(title)")
        fulfill(rebuilt, whenTitleOf: sut, is: title)
        wait(for: [rebuilt], timeout: 1)
    }

    /// Observation reports one change, before it is applied, so the check repeats until the title matches.
    func fulfill(_ expectation: XCTestExpectation, whenTitleOf sut: DateSwitcherViewModel, is title: String) {
        let current = withObservationTracking {
            sut.formattedDate
        } onChange: {
            Task { @MainActor in
                self.fulfill(expectation, whenTitleOf: sut, is: title)
            }
        }
        if current == title {
            expectation.fulfill()
        }
    }

    func testPeriodChangeIsReported() {
        let sut = makeSUT(period: .day(Self.now))
        var reported: [SelectedPeriod] = []
        sut.onPeriodChange = { reported.append($0) }

        sut.navigateDate(direction: -1)

        XCTAssertEqual(reported, [sut.selectedPeriod])
    }

    func makeSUT(
        period: SelectedPeriod,
        now: Date = DateSwitcherViewModelTests.now
    ) -> DateSwitcherViewModel {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM"
        formatter.timeZone = TimeZone(identifier: "Europe/Berlin")
        return DateSwitcherViewModel(
            selectedPeriod: period,
            periodFormatter: DatePeriodFormatter(
                day: { [unowned self] date in "\(prefix!)-\(formatter.string(from: date))" },
                month: { [unowned self] month, year in "\(prefix!)-\(month)/\(year)" },
                changes: changes.eraseToAnyPublisher()
            ),
            calendar: PeriodCalendar(
                current: { [unowned self] in calendar },
                changes: calendarChanges.eraseToAnyPublisher()
            ),
            now: { now }
        )
    }
}
