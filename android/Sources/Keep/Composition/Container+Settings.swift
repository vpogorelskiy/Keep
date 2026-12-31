import About
import AboutApi
import Analytics
import AppLockApi
import CoreDomain
import CoreUtilities
import Currencies
import CurrenciesApi
import Export
import ExportApi
import FactoryKit
import Foundation
import HelpApi
import IconPicker
import IconPickerApi
import Icons
import Recurring
import RecurringApi
import Settings
import SettingsApi
import SharedAccess
import SharedAccessApi
import StorageApi
import Tags
import TagsApi
import Transactions
import TransactionsApi

// Wiring of Settings and what only it opens, in Android's composition root (ADR 0084); iOS has Integration's
// `Container+Settings`, `+Export` and `+IconPicker`.
extension Container {
    var settingsViewsFactory: Factory<SettingsViewsFactory> {
        self { MainActor.assumeIsolated { SettingsViewsFactoryImpl(deps: AndroidSettingsViewsFactoryDeps()) } }.shared
    }

    var seedDefaultDataUseCase: Factory<SeedDefaultDataUseCase> {
        self { SeedDefaultDataUseCaseImpl(seeder: self.localStoreHydrationService()) }.shared
    }

    var importTransactionsUseCase: Factory<ImportTransactionsUseCase> {
        self { ImportTransactionsUseCaseImpl(deps: AndroidImportTransactionsUseCaseDeps()) }.shared
    }

    var exportViewsFactory: Factory<ExportViewsFactory> {
        self { MainActor.assumeIsolated { ExportViewsFactoryImpl(deps: AndroidExportViewsFactoryDeps()) } }.shared
    }

    /// Without the base forms that iOS finds with `NaturalLanguage`, words are matched as typed (ADR 0081).
    var iconPickerViewsFactory: Factory<IconPickerViewsFactory> {
        self { IconPickerViewsFactoryImpl(suggester: IconSuggester(search: .shared)) }.singleton
    }

    /// Replaces About's own registration, whose usage statistics switch has nothing to control on Android.
    func registerAbout() {
        // TODO(KEEP-148): pass the consent controller once Android sends analytics.
        aboutViewsFactory.register { MainActor.assumeIsolated { AboutViewsFactoryImpl(usageStatistics: nil) } }
    }
}

// MARK: - Deps

@MainActor
private struct AndroidSettingsViewsFactoryDeps: SettingsViewsFactoryImplDeps {
    // TODO(KEEP-149): lock the app on Android.
    let appLockSettings: (any AppLockSettingsManaging)? = nil
    /// Tips are TipKit's, and their preview belongs to the developer section, which Android hides.
    let featureTipPreviewing: (any FeatureTipPreviewing)? = nil
    var userDefaultsStorage: UserDefaultsStorageProtocol { Container.shared.userDefaultsStorage() }
    var appDateFormatter: AppDateFormatter { Container.shared.appDateFormatter() }
    var appCalendar: AppCalendar { Container.shared.appCalendar() }
    var setDefaultCurrencyUseCase: SetDefaultCurrencyUseCase { Container.shared.setDefaultCurrencyUseCase() }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { Container.shared.configureCloudSharingUseCase() }
    var disableCloudSharingUseCase: DisableCloudSharingUseCase { Container.shared.disableCloudSharingUseCase() }
    var eraseDataUseCase: EraseDataUseCase { Container.shared.eraseDataUseCase() }
    var seedDefaultDataUseCase: SeedDefaultDataUseCase { Container.shared.seedDefaultDataUseCase() }

    func recurringRuleCounts() -> AsyncStream<Int> {
        Container.shared.observeRecurringRulesUseCase().execute().mapped(\.count)
    }

    func tagCounts() -> AsyncStream<Int> {
        Container.shared.observeTagsUseCase().execute().mapped(\.count)
    }

    func setAppLanguage(_ identifier: String?) {
        AppLanguageSetting().select(identifier)
    }
}

private struct AndroidExportViewsFactoryDeps: ExportViewsFactoryImplDeps {
    let uiTestImportFileURL: URL? = nil
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var importTransactionsUseCase: ImportTransactionsUseCase { Container.shared.importTransactionsUseCase() }
    var exportTransactionsUseCase: ExportTransactionsUseCase { Container.shared.exportTransactionsUseCase() }
    var exportExampleCSVUseCase: ExportExampleCSVUseCase { Container.shared.exportExampleCSVUseCase() }

    func formattedDay(_ date: Date) -> String {
        Container.shared.appDateFormatter().string(fromDay: date)
    }
}

private struct AndroidImportTransactionsUseCaseDeps: ImportTransactionsUseCaseImplDeps {
    var transactionRepository: TransactionRepository { Container.shared.transactionRepository() }
    var accountRepository: AccountRepository { Container.shared.accountRepository() }
    var categoryRepository: CategoryRepository { Container.shared.categoryRepository() }
    var saveGroupTransactionUseCase: any SaveGroupTransactionUseCase { Container.shared.saveGroupTransactionUseCase() }
    var defaultCurrencyCode: String { Container.shared.userDefaultsStorage().defaultCurrencyId }
}
