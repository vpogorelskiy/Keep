@testable import CoreUtilities
import Observation
import TestSupport
import XCTest

@MainActor
final class AppCalendarTests: XCTestCase {
    // `Foundation.`: a skipstone module has a `UserDefaults` of its own on Android, which needs the JVM.
    private var defaults: Foundation.UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!

    // `async`, so that they run on the main actor on Android too.
    override func setUp() async throws {
        try await super.setUp()
        suiteName = "AppCalendarTests.\(UUID().uuidString)"
        defaults = Foundation.UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try await super.tearDown()
    }

    // MARK: - Persistence

    func testDefaultsToSystemAndKeepsTheDeviceFirstWeekday() {
        let sut = AppCalendar(storage: storage)

        XCTAssertEqual(sut.firstWeekday, .system)
        XCTAssertEqual(sut.calendar.firstWeekday, Calendar.current.firstWeekday)
    }

    func testSetFirstWeekdayPersistsAcrossInstances() {
        AppCalendar(storage: storage).setFirstWeekday(.saturday)

        XCTAssertEqual(storage.firstWeekday, .saturday)
        let relaunched = AppCalendar(storage: storage)
        XCTAssertEqual(relaunched.firstWeekday, .saturday)
        XCTAssertEqual(relaunched.calendar.firstWeekday, 7)
    }

    func testUnknownStoredValueFallsBackToSystem() {
        defaults.set(42, forKey: UserDefaultsKey.firstWeekday.rawValue)

        XCTAssertEqual(AppCalendar(storage: storage).firstWeekday, .system)
    }

    func testChoosingSystemAgainFollowsTheDevice() {
        let sut = AppCalendar(storage: storage)
        sut.setFirstWeekday(.monday)
        sut.setFirstWeekday(.system)

        XCTAssertEqual(sut.calendar.firstWeekday, Calendar.current.firstWeekday)
    }

    // MARK: - Notifications

    func testCalendarUpdatesSendTheNewCalendarAfterItIsApplied() async {
        let sut = AppCalendar(storage: storage)
        let calendars = StreamRecorder(sut.calendarUpdates())
        await waitUntil { calendars.values.count == 1 }

        sut.setFirstWeekday(.wednesday)
        sut.setFirstWeekday(.wednesday)

        await waitUntil { calendars.values.count == 2 }
        calendars.stop()
        XCTAssertEqual(calendars.values.map(\.firstWeekday), [
            Calendar.current.firstWeekday,
            4
        ], "sends once, after the change, not for the same value")
    }

    func testTimeZoneChangePostedOffTheMainThread_SendsTheCalendarAgain() async {
        let sut = AppCalendar(storage: storage)
        let calendars = StreamRecorder(sut.calendarUpdates())
        await waitUntil { calendars.values.count == 1 }

        DispatchQueue.global().async {
            NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        }

        await waitUntil { calendars.values.count == 2 }
        calendars.stop()
    }

    // MARK: - Weekday Order

    func testSetFirstWeekday_InvalidatesWhatReadTheCalendar() {
        let sut = AppCalendar(storage: storage)
        let invalidated = expectation(description: "the calendar read was invalidated")
        withObservationTracking {
            _ = sut.calendar
        } onChange: {
            invalidated.fulfill()
        }

        sut.setFirstWeekday(.monday)

        wait(for: [invalidated], timeout: 1)
        XCTAssertEqual(sut.calendar.firstWeekday, 2)
    }

    func testWeekdaysStartWithTheCalendarFirstWeekday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2

        XCTAssertEqual(
            FirstWeekday.weekdays(in: calendar),
            [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]
        )
    }

    func testWeekdayNamesComeFromTheCalendarLocale() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")

        XCTAssertEqual(FirstWeekday.monday.name(in: calendar), "Monday")
        XCTAssertNil(FirstWeekday.system.name(in: calendar))
    }
}
