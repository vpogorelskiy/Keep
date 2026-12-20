import Combine
import CoreUtilities
import CurrenciesApi
import FactoryKit
@testable import Settings
import SettingsApi
import TestSupport
import XCTest

@MainActor
final class SettingsViewModelCurrencyTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var storage: UserDefaultsStorage!
    private var setDefault: SpySetDefaultCurrency!
    private var sut: SettingsViewModel!

    override func setUpWithError() throws {
        try super.setUpWithError()
        suiteName = "SettingsViewModelCurrencyTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        storage = UserDefaultsStorage(defaults: defaults)
        storage.set("USD", forKey: .defaultCurrencyId)

        let storage = storage!
        Container.shared.userDefaultsStorage.register { storage }
        Container.shared.appDateFormatter.register {
            AppDateFormatter(storage: storage, locale: Locale(identifier: "en_US"))
        }

        setDefault = SpySetDefaultCurrency()
        sut = SettingsViewModel(
            setDefaultCurrencyUseCase: setDefault,
            configureCloudSharingUseCase: NoOpUseCase(),
            disableCloudSharingUseCase: NoOpUseCase(),
            eraseDataUseCase: NoOpUseCase(),
            seedDefaultDataUseCase: NoOpUseCase(),
            appLockSettings: AppLockSettingsFake()
        )
    }

    override func tearDown() {
        sut = nil
        Container.shared.reset()
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testChangingTheDefaultGoesThroughTheUseCaseOnce() async {
        sut.setDefaultCurrencyId("EUR")

        await waitUntil { self.setDefault.received == ["EUR"] }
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

    func testRecurringRuleCountFollowsThePublisher() async {
        let counts = CurrentValueSubject<Int, Never>(2)
        let viewModel = SettingsViewModel(
            setDefaultCurrencyUseCase: setDefault,
            configureCloudSharingUseCase: NoOpUseCase(),
            disableCloudSharingUseCase: NoOpUseCase(),
            eraseDataUseCase: NoOpUseCase(),
            seedDefaultDataUseCase: NoOpUseCase(),
            appLockSettings: AppLockSettingsFake(),
            recurringRuleCount: counts.eraseToAnyPublisher()
        )
        await waitUntil { viewModel.recurringRuleCount == 2 }

        counts.send(3)

        await waitUntil { viewModel.recurringRuleCount == 3 }
    }

    func testRecurringRuleCountIsUnknownWithoutAPublisher() {
        XCTAssertNil(sut.recurringRuleCount)
    }

    func testTagCountFollowsThePublisher() async {
        let counts = CurrentValueSubject<Int, Never>(4)
        let viewModel = SettingsViewModel(
            setDefaultCurrencyUseCase: setDefault,
            configureCloudSharingUseCase: NoOpUseCase(),
            disableCloudSharingUseCase: NoOpUseCase(),
            eraseDataUseCase: NoOpUseCase(),
            seedDefaultDataUseCase: NoOpUseCase(),
            appLockSettings: AppLockSettingsFake(),
            tagCount: counts.eraseToAnyPublisher()
        )
        await waitUntil { viewModel.tagCount == 4 }

        counts.send(5)

        await waitUntil { viewModel.tagCount == 5 }
        XCTAssertNil(sut.tagCount, "unknown without a publisher")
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

private struct NoOpUseCase: ConfigureCloudSharingUseCase, DisableCloudSharingUseCase, EraseDataUseCase,
    SeedDefaultDataUseCase {
    func execute() async throws {}
    func execute(folderURL: URL, fileName: String) async throws {}
    func execute(folderURL: URL) async throws {}
}
