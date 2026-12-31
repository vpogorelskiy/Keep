import AppLockApi
import Assets
import CoreUtilities
import CurrenciesApi
@testable import Settings
import Foundation
import SettingsApi
import XCTest

/// The App lock row: the toggle authenticates first, a cancel leaves it, the delay is stored.
@MainActor
final class SettingsViewModelAppLockTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() async throws {
        try await super.setUp()
        suiteName = "SettingsViewModelAppLockTests.\(UUID().uuidString)"
        defaults = Foundation.UserDefaults(suiteName: suiteName)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
        try await super.tearDown()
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

    // MARK: - Without App lock

    func testWithoutAppLock_TheSectionIsHiddenAndLockIsOff() async {
        let sut = SettingsViewModel(
            deps: SettingsViewModelTestDeps(storage: UserDefaultsStorage(defaults: defaults), appLockSettings: nil)
        )

        sut.refreshAppLock()
        await sut.setAppLockEnabled(true)

        XCTAssertFalse(sut.showsAppLock)
        XCTAssertFalse(sut.appLock.isEnabled)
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

    private var defaults: Foundation.UserDefaults!
    private var suiteName: String!
}

// MARK: - Private Methods

private extension SettingsViewModelAppLockTests {
    func makeSUT(_ appLock: AppLockSettingsFake) -> SettingsViewModel {
        SettingsViewModel(
            deps: SettingsViewModelTestDeps(
                storage: UserDefaultsStorage(defaults: defaults),
                appLockSettings: appLock
            )
        )
    }
}
