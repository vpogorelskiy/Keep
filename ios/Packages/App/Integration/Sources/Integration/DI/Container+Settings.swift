import AppLock
import AppLockApi
import CoreUtilities
import Currencies
import CurrenciesApi
import FactoryKit
import Help
import HelpApi
import Recurring
import Settings
import SettingsApi
import SharedAccess
import StorageApi
import Tags

@MainActor
struct ContainerSettingsViewsFactoryDeps: SettingsViewsFactoryImplDeps {
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var appCalendar: AppCalendar { Container.shared.appCalendar() }
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { Container.shared.setDefaultCurrencyUseCase() }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { Container.shared.configureCloudSharingUseCase() }
    var disableCloudSharingUseCase: DisableCloudSharingUseCase { Container.shared.disableCloudSharingUseCase() }
    var eraseDataUseCase: EraseDataUseCase { Container.shared.eraseDataUseCase() }
    var seedDefaultDataUseCase: SeedDefaultDataUseCase { Container.shared.seedDefaultDataUseCase() }
    var appLockSettings: (any AppLockSettingsManaging)? { Container.shared.appLockSettings() }
    /// The tips belong to Help, which Settings can't import.
    var featureTipPreviewing: (any FeatureTipPreviewing)? { Container.shared.featureTipPreviewing() }

    /// Recurring rules belong to Recurring, which Settings can't import.
    func recurringRuleCounts() -> AsyncStream<Int> {
        Container.shared.observeRecurringRulesUseCase().execute().mapped(\.count)
    }

    /// Tags belong to the Tags feature, which Settings can't import.
    func tagCounts() -> AsyncStream<Int> {
        Container.shared.observeTagsUseCase().execute().mapped(\.count)
    }
}

extension Container {
    var settingsViewsFactory: Factory<SettingsViewsFactory> {
        self {
            MainActor.assumeIsolated {
                SettingsViewsFactoryImpl(deps: ContainerSettingsViewsFactoryDeps())
            }
        }.shared
    }

    /// Registered here (not in Container+Settings) because the impl needs the
    /// `LocalStoreHydrationService` that Integration builds with other features' types.
    var seedDefaultDataUseCase: Factory<SeedDefaultDataUseCase> {
        self { SeedDefaultDataUseCaseImpl(seeder: self.localStoreHydrationService()) }
            .shared
    }
}
