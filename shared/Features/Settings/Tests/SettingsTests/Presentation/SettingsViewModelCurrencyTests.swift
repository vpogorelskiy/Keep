import CoreUtilities
import CurrenciesApi
import Foundation
import Observation
@testable import Settings
import SettingsApi
import TestSupport
import XCTest

@MainActor
final class SettingsViewModelCurrencyTests: XCTestCase {
    private var defaults: Foundation.UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!
    private var setDefault: SpySetDefaultCurrency!
    private var sut: SettingsViewModel!

    override func setUp() async throws {
        try await super.setUp()
        suiteName = "SettingsViewModelCurrencyTests.\(UUID().uuidString)"
        defaults = Foundation.UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)
        storage.set("USD", forKey: .defaultCurrencyId)

        setDefault = SpySetDefaultCurrency()
        sut = SettingsViewModel(
            deps: SettingsViewModelTestDeps(
                storage: storage,
                appLockSettings: AppLockSettingsFake(),
                setDefaultCurrencyUseCase: setDefault
            )
        )
    }

    override func tearDown() async throws {
        sut = nil
        defaults.removePersistentDomain(forName: suiteName)
        try await super.tearDown()
    }

    func testChangingTheDefaultGoesThroughTheUseCaseOnce() async {
        sut.setDefaultCurrencyId("EUR")

        await waitUntil { self.setDefault.received == ["EUR"] }
    }

    /// The default lives in `UserDefaults`, which Observation can't see: the view model says when to re-read.
    func testChangingTheDefault_InvalidatesWhatReadIt() async {
        let invalidated = expectation(description: "readers of defaultCurrencyId are invalidated")
        withObservationTracking {
            _ = sut.defaultCurrencyId
        } onChange: {
            invalidated.fulfill()
        }

        sut.setDefaultCurrencyId("EUR")

        await fulfillment(of: [invalidated], timeout: 1)
    }

    func testRefreshingTheCurrencyValues_InvalidatesThePinnedCount() {
        let invalidated = expectation(description: "readers of pinnedCurrenciesCount are invalidated")
        withObservationTracking {
            _ = sut.pinnedCurrenciesCount
        } onChange: {
            invalidated.fulfill()
        }
        storage.pinnedCurrencyIds = ["EUR"]

        sut.refreshCurrencyValues()

        wait(for: [invalidated], timeout: 1)
    }

    func testChangingTheVoiceLanguage_InvalidatesItsLabel() async {
        let invalidated = invalidation(of: "voiceRecognitionLanguageLabel") { _ = sut.voiceRecognitionLanguageLabel }

        sut.setVoiceRecognitionLanguage("de-DE")

        await fulfillment(of: [invalidated], timeout: 1)
        XCTAssertEqual(sut.voiceRecognitionLanguageIdentifier, "de-DE")
    }

    func testChangingTheAppLanguage_InvalidatesItsLabel() async {
        storage.appUILanguage = "de"
        let invalidated = invalidation(of: "currentUILanguageLabel") { _ = sut.currentUILanguageLabel }

        sut.selectUILanguage(.system)

        await fulfillment(of: [invalidated], timeout: 1)
        XCTAssertNil(sut.currentUILanguageIdentifier)
    }

    func testChoosingAnAppLanguage_SetsItAndAsksForARestart() throws {
        let deps = SettingsViewModelTestDeps(storage: storage, appLockSettings: AppLockSettingsFake())
        let viewModel = SettingsViewModel(deps: deps)
        let german = try XCTUnwrap(AppLanguage.curated.first { $0.id == "de-DE" })

        viewModel.selectUILanguage(german)

        XCTAssertEqual(deps.appLanguages, ["de-DE"])
        XCTAssertEqual(viewModel.currentUILanguageIdentifier, "de-DE")
        XCTAssertTrue(viewModel.showLanguageRestartAlert)

        viewModel.selectUILanguage(.system)

        XCTAssertEqual(deps.appLanguages, ["de-DE", nil])
        XCTAssertNil(viewModel.currentUILanguageIdentifier)
    }

    func testChoosingTheCurrentDefaultDoesNothing() async throws {
        sut.setDefaultCurrencyId("USD")

        // Nothing to wait for: give a fire-and-forget task the chance to run.
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(setDefault.received.isEmpty)
    }

    func testPinnedCountIsOneWithNothingStored() {
        XCTAssertEqual(sut.pinnedCurrenciesCount, 1)
    }

    func testPinnedCountDoesNotCountTheDefaultTwice() {
        storage.pinnedCurrencyIds = ["USD", "EUR"]

        XCTAssertEqual(sut.pinnedCurrenciesCount, 2)
    }

    func testRecurringRuleCountFollowsTheStream() async {
        let deps = SettingsViewModelTestDeps(storage: storage, appLockSettings: AppLockSettingsFake())
        deps.ruleCounts.send(2)
        let viewModel = SettingsViewModel(deps: deps)
        // The screen's `.task`, which follows the counts.
        let following = Task { await viewModel.start() }

        await waitUntil { viewModel.recurringRuleCount == 2 }

        deps.ruleCounts.send(3)

        await waitUntil { viewModel.recurringRuleCount == 3 }
        following.cancel()
    }

    func testRecurringRuleCountIsUnknownWithoutAValue() {
        XCTAssertNil(sut.recurringRuleCount)
    }

    func testTagCountFollowsTheStream() async {
        let deps = SettingsViewModelTestDeps(storage: storage, appLockSettings: AppLockSettingsFake())
        deps.tagsCounts.send(4)
        let viewModel = SettingsViewModel(deps: deps)
        let following = Task { await viewModel.start() }

        await waitUntil { viewModel.tagCount == 4 }

        deps.tagsCounts.send(5)

        await waitUntil { viewModel.tagCount == 5 }
        following.cancel()
        XCTAssertNil(sut.tagCount, "unknown without a value")
    }

    func testPinnedCountIncludesADefaultThatIsNotStored() {
        storage.pinnedCurrencyIds = ["EUR", "CHF"]

        XCTAssertEqual(sut.pinnedCurrenciesCount, 3)
    }
}

private final class SpySetDefaultCurrency: SetDefaultCurrencyUseCase, @unchecked Sendable {
    private(set) var received: [String] = []

    func execute(currencyId: String) async {
        received.append(currencyId)
    }
}

