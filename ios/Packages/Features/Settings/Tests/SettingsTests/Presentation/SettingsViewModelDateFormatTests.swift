import Combine
import CoreDomain
import CoreUtilities
import CurrenciesApi
import FactoryKit
@testable import Settings
import SettingsApi
import XCTest

@MainActor
final class SettingsViewModelDateFormatTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!
    private var appDateFormatter: AppDateFormatter!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "SettingsViewModelDateFormatTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)

        let storage = storage!
        Container.shared.userDefaultsStorage.register { storage }
    }

    override func tearDown() {
        Container.shared.reset()
        defaults.removePersistentDomain(forName: suiteName)
        appDateFormatter = nil
        super.tearDown()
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
        let calendar = AppCalendar(storage: storage)
        Container.shared.appCalendar.register { calendar }
        let sut = makeSUT()

        sut.selectFirstWeekday(.saturday)

        XCTAssertEqual(sut.currentFirstWeekday, .saturday)
        XCTAssertEqual(storage.firstWeekday, .saturday)
        XCTAssertEqual(calendar.calendar.firstWeekday, 7)
        XCTAssertEqual(sut.firstWeekdayValue, FirstWeekday.saturday.name(in: .current))
    }

    // MARK: - Helpers

    private func makeSUT() -> SettingsViewModel {
        let formatter = AppDateFormatter(storage: storage, locale: Locale(identifier: "en_US"))
        appDateFormatter = formatter
        Container.shared.appDateFormatter.register { formatter }
        return SettingsViewModel(
            setDefaultCurrencyUseCase: StubUseCase(),
            configureCloudSharingUseCase: StubUseCase(),
            disableCloudSharingUseCase: StubUseCase(),
            eraseDataUseCase: StubUseCase(),
            seedDefaultDataUseCase: StubUseCase(),
            appLockSettings: AppLockSettingsFake()
        )
    }
}

/// No-op implementation of the Settings use cases; none of them run in these tests.
private struct StubUseCase: SetDefaultCurrencyUseCase, ConfigureCloudSharingUseCase,
    DisableCloudSharingUseCase, EraseDataUseCase, SeedDefaultDataUseCase {
    func execute() async throws {}
    func execute(currencyId: String) async {}
    func execute(folderURL: URL, fileName: String) async throws {}
    func execute(folderURL: URL) async throws {}
}
