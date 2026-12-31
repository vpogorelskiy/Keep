import AppLockApi
import CoreUtilities
import CurrenciesApi
import Foundation
import HelpApi
import SettingsApi
import StorageApi
@testable import Settings
import TestSupport

/// `SettingsViewModelDeps` backed by the test's storage, with the use cases and fakes the tests replace.
@MainActor
final class SettingsViewModelTestDeps: SettingsViewModelDeps {
    // MARK: - Public Variables

    let userDefaultsStorage: UserDefaultsStorageProtocol
    let appDateFormatter: AppDateFormatter
    let appCalendar: AppCalendar
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase
    var disableCloudSharingUseCase: DisableCloudSharingUseCase
    var eraseDataUseCase: EraseDataUseCase
    var seedDefaultDataUseCase: SeedDefaultDataUseCase
    var appLockSettings: (any AppLockSettingsManaging)?
    var featureTipPreviewing: (any FeatureTipPreviewing)?
    /// Drives Manage › Recurring's value; nothing is sent until the test sends.
    let ruleCounts = AsyncStreamStub<Int>()
    /// Drives Manage › Tags' value; nothing is sent until the test sends.
    let tagsCounts = AsyncStreamStub<Int>()
    /// The languages the view model asked the app to start in, `nil` for the device's.
    private(set) var appLanguages: [String?] = []

    // MARK: - Constructors

    init(
        storage: UserDefaultsStorageProtocol,
        appLockSettings: (any AppLockSettingsManaging)?,
        setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase = NoOpSettingsUseCase(),
        configureCloudSharingUseCase: ConfigureCloudSharingUseCase = NoOpSettingsUseCase(),
        disableCloudSharingUseCase: DisableCloudSharingUseCase = NoOpSettingsUseCase(),
        eraseDataUseCase: EraseDataUseCase = NoOpSettingsUseCase(),
        seedDefaultDataUseCase: SeedDefaultDataUseCase = NoOpSettingsUseCase(),
        featureTipPreviewing: (any FeatureTipPreviewing)? = nil
    ) {
        userDefaultsStorage = storage
        appDateFormatter = AppDateFormatter(storage: storage, locale: Locale(identifier: "en_US"))
        appCalendar = AppCalendar(storage: storage)
        self.setDefaultCurrencyUseCase = setDefaultCurrencyUseCase
        self.configureCloudSharingUseCase = configureCloudSharingUseCase
        self.disableCloudSharingUseCase = disableCloudSharingUseCase
        self.eraseDataUseCase = eraseDataUseCase
        self.seedDefaultDataUseCase = seedDefaultDataUseCase
        self.appLockSettings = appLockSettings
        self.featureTipPreviewing = featureTipPreviewing
    }

    // MARK: - SettingsViewModelDeps

    func recurringRuleCounts() -> AsyncStream<Int> {
        ruleCounts.makeStream()
    }

    func tagCounts() -> AsyncStream<Int> {
        tagsCounts.makeStream()
    }

    func setAppLanguage(_ identifier: String?) {
        appLanguages.append(identifier)
    }
}

/// No-op implementation of the Settings use cases the tests don't exercise.
struct NoOpSettingsUseCase: SetDefaultCurrencyUseCase, ConfigureCloudSharingUseCase,
    DisableCloudSharingUseCase, EraseDataUseCase, SeedDefaultDataUseCase {
    func execute() async throws {}
    func execute(currencyId: String) async {}
    func execute(folderURL: URL, fileName: String) async throws {}
    func execute(folderURL: URL) async throws {}
}
