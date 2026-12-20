#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
@testable import CoreUtilities
import XCTest

@MainActor
final class AppCalendarTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!
    private var cancellables = Set<AnyCancellable>()

    override func setUp() {
        super.setUp()
        suiteName = "AppCalendarTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        cancellables.removeAll()
        super.tearDown()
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

    func testCalendarDidChangeEmitsAfterTheNewCalendarIsApplied() {
        let sut = AppCalendar(storage: storage)
        var firstWeekdaysOnChange: [Int] = []
        sut.calendarDidChange
            .sink { firstWeekdaysOnChange.append(sut.calendar.firstWeekday) }
            .store(in: &cancellables)

        sut.setFirstWeekday(.wednesday)
        sut.setFirstWeekday(.wednesday)

        XCTAssertEqual(firstWeekdaysOnChange, [4], "emits once, after the change, not for the same value")
    }

    // MARK: - Weekday Order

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
