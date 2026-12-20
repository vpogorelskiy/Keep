import AppLockApi
import Assets
import Combine
import CoreUtilities
import CurrenciesApi
import FactoryKit
@testable import Settings
import SettingsApi
import XCTest

/// The App lock row: the toggle authenticates first, a cancel leaves it, the delay is stored.
@MainActor
final class SettingsViewModelAppLockTests: XCTestCase {
    // MARK: - Public Methods

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "SettingsViewModelAppLockTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)

        let storage = UserDefaultsStorage(defaults: defaults)
        Container.shared.userDefaultsStorage.register { storage }
        Container.shared.appDateFormatter.register {
            AppDateFormatter(storage: storage, locale: Locale(identifier: "en_US"))
        }
    }

    override func tearDown() {
        Container.shared.reset()
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - Refresh

    func testRefreshCopiesStateAndRereadsAvailability() {
        let appLock = AppLockSettingsFake()
        appLock.isEnabled = true
        appLock.delay = .fiveMinutes
        appLock.availability = .available(.touchID)
        let sut = makeSUT(appLock)

        sut.refreshAppLock()

        XCTAssertEqual(appLock.refreshCount, 1)
        XCTAssertTrue(sut.appLock.isEnabled)
        XCTAssertEqual(sut.appLock.delay, .fiveMinutes)
        XCTAssertEqual(sut.appLock.availability, .available(.touchID))
    }

    // MARK: - Toggle

    func testTurningOnAuthenticatesWithTheTurnOnReason() async {
        let appLock = AppLockSettingsFake()
        let sut = makeSUT(appLock)

        await sut.setAppLockEnabled(true)

        XCTAssertEqual(appLock.reasons, [Strings.Settings.appLockTurnOnReason])
        XCTAssertTrue(sut.appLock.isEnabled)
    }

    func testTurningOffAuthenticatesWithTheTurnOffReason() async {
        let appLock = AppLockSettingsFake()
        appLock.isEnabled = true
        let sut = makeSUT(appLock)

        await sut.setAppLockEnabled(false)

        XCTAssertEqual(appLock.reasons, [Strings.Settings.appLockTurnOffReason])
        XCTAssertFalse(sut.appLock.isEnabled)
    }

    func testCancelledAuthenticationKeepsTheToggle() async {
        let appLock = AppLockSettingsFake()
        appLock.authenticates = false
        let sut = makeSUT(appLock)

        await sut.setAppLockEnabled(true)

        XCTAssertFalse(sut.appLock.isEnabled)
        XCTAssertFalse(appLock.isEnabled)
    }

    func testCancelledTurnOffKeepsTheToggleOn() async {
        let appLock = AppLockSettingsFake()
        appLock.isEnabled = true
        appLock.authenticates = false
        let sut = makeSUT(appLock)
        sut.refreshAppLock()

        await sut.setAppLockEnabled(false)

        XCTAssertTrue(sut.appLock.isEnabled)
        XCTAssertTrue(appLock.isEnabled)
    }

    func testPasscodeRemovedDuringThePromptShowsTheRowAsUnavailable() async {
        let appLock = AppLockSettingsFake()
        appLock.authenticates = false
        appLock.availabilityAfterPrompt = .unavailable
        let sut = makeSUT(appLock)
        sut.refreshAppLock()

        await sut.setAppLockEnabled(true)

        XCTAssertEqual(sut.appLock.availability, .unavailable)
        XCTAssertFalse(sut.appLock.isEnabled)
    }

    // MARK: - Delay

    func testSelectingADelayStoresIt() {
        let appLock = AppLockSettingsFake()
        let sut = makeSUT(appLock)

        sut.selectAppLockDelay(.oneMinute)

        XCTAssertEqual(appLock.delay, .oneMinute)
        XCTAssertEqual(sut.appLockDelay, .oneMinute)
    }

    // MARK: - Private Variables

    private var defaults: UserDefaults!
    private var suiteName: String!
}

// MARK: - Private Methods

private extension SettingsViewModelAppLockTests {
    func makeSUT(_ appLock: AppLockSettingsFake) -> SettingsViewModel {
        SettingsViewModel(
            setDefaultCurrencyUseCase: AppLockTestsNoOpUseCase(),
            configureCloudSharingUseCase: AppLockTestsNoOpUseCase(),
            disableCloudSharingUseCase: AppLockTestsNoOpUseCase(),
            eraseDataUseCase: AppLockTestsNoOpUseCase(),
            seedDefaultDataUseCase: AppLockTestsNoOpUseCase(),
            appLockSettings: appLock
        )
    }
}

/// The Settings use cases these tests don't exercise.
private struct AppLockTestsNoOpUseCase: SetDefaultCurrencyUseCase, ConfigureCloudSharingUseCase,
    DisableCloudSharingUseCase, EraseDataUseCase, SeedDefaultDataUseCase {
    func execute() async throws {}
    func execute(currencyId: String) async {}
    func execute(folderURL: URL, fileName: String) async throws {}
    func execute(folderURL: URL) async throws {}
}
