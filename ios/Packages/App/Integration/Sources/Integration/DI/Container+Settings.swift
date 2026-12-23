import AppLock
import AppLockApi
import CombineCompat
import Currencies
import CurrenciesApi
import FactoryKit
import Help
import HelpApi
import Recurring
import Settings
import SettingsApi
import StorageApi
import Tags

private struct ContainerSettingsViewsFactoryDeps: SettingsViewsFactoryImplDeps {
    /// The tips belong to Help, which Settings can't import.
    var featureTipPreviewing: any FeatureTipPreviewing { Container.shared.featureTipPreviewing() }
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { Container.shared.setDefaultCurrencyUseCase() }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { Container.shared.configureCloudSharingUseCase() }
    var disableCloudSharingUseCase: DisableCloudSharingUseCase { Container.shared.disableCloudSharingUseCase() }
    var eraseDataUseCase: EraseDataUseCase { Container.shared.eraseDataUseCase() }
    var seedDefaultDataUseCase: SeedDefaultDataUseCase { Container.shared.seedDefaultDataUseCase() }
    var appLockSettings: any AppLockSettingsManaging { Container.shared.appLockSettings() }
    /// Recurring rules belong to Recurring, which Settings can't import.
    // TODO(KEEP-136): pass the stream once SettingsViewModel reads it with `for await`.
    var recurringRuleCount: AnyPublisher<Int, Never> {
        AnyPublisher.following { Container.shared.observeRecurringRulesUseCase().execute() }
            .map(\.count)
            .eraseToAnyPublisher()
    }
    /// Tags belong to the Tags feature, which Settings can't import.
    // TODO(KEEP-136): pass the stream once SettingsViewModel reads it with `for await`.
    var tagCount: AnyPublisher<Int, Never> {
        AnyPublisher.following { Container.shared.observeTagsUseCase().execute() }
            .map(\.count)
            .eraseToAnyPublisher()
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
