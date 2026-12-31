import CoreDomain
import CoreUtilities
import CurrenciesApi
@testable import Settings
import Foundation
import SettingsApi
import XCTest

@MainActor
final class SettingsViewModelDateFormatTests: XCTestCase {
    private var defaults: Foundation.UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!
    private var appDateFormatter: AppDateFormatter!

    override func setUp() async throws {
        try await super.setUp()
        suiteName = "SettingsViewModelDateFormatTests.\(UUID().uuidString)"
        defaults = Foundation.UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        appDateFormatter = nil
        try await super.tearDown()
    }

    // MARK: - Tests

    func testCurrentDateFormatIsLoadedFromStorage() {
        storage.appDateFormat = .iso
        let sut = makeSUT()
        XCTAssertEqual(sut.currentDateFormat, .iso)
    }

    func testSelectDateFormatPersistsAndPublishes() {
        let sut = makeSUT()

        sut.selectDateFormat(.monthDayNumeric)

        XCTAssertEqual(sut.currentDateFormat, .monthDayNumeric)
        XCTAssertEqual(appDateFormatter.format, .monthDayNumeric)
        XCTAssertEqual(storage.appDateFormat, .monthDayNumeric)
    }

    func testDateFormatPreviewUsesGivenFormat() {
        let sut = makeSUT()
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 30, hour: 12))!

        XCTAssertEqual(sut.dateFormatPreview(.iso, date: date), "2026-10-30")
        XCTAssertEqual(sut.dateFormatPreview(.systemFull, date: date), "October 30, 2026")
    }

    // MARK: - First Day of Week

    func testFirstWeekdayDefaultsToSystem() {
        let sut = makeSUT()

        XCTAssertEqual(sut.currentFirstWeekday, .system)
        XCTAssertEqual(sut.firstWeekdayOptions.first, .system)
        XCTAssertEqual(sut.firstWeekdayOptions.count, 8)
        XCTAssertNotNil(sut.firstWeekdaySubtitle(.system), "the device's own first day")
        XCTAssertNil(sut.firstWeekdaySubtitle(.monday))
    }

    func testSelectFirstWeekdayPersistsAndAppliesToTheAppCalendar() {
        let deps = SettingsViewModelTestDeps(storage: storage, appLockSettings: AppLockSettingsFake())
        let calendar = deps.appCalendar
        let sut = SettingsViewModel(deps: deps)

        sut.selectFirstWeekday(.saturday)

        XCTAssertEqual(sut.currentFirstWeekday, .saturday)
        XCTAssertEqual(storage.firstWeekday, .saturday)
        XCTAssertEqual(calendar.calendar.firstWeekday, 7)
        XCTAssertEqual(sut.firstWeekdayValue, FirstWeekday.saturday.name(in: .current))
    }

    // MARK: - Helpers

    private func makeSUT() -> SettingsViewModel {
        let deps = SettingsViewModelTestDeps(storage: storage, appLockSettings: AppLockSettingsFake())
        appDateFormatter = deps.appDateFormatter
        return SettingsViewModel(deps: deps)
    }
}
