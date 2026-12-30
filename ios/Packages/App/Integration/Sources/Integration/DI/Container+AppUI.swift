import Analytics
import AppLock
import AppUI
import AutomergeStoreApi
import CoreUI
import Currencies
import DevTools
import FactoryKit
import Foundation
import Help
import IntroGuide
import IntroGuideApi
import Monetization
import Recurring
import RecurringApi
import Settings
import SettingsApi
import SharedAccess
import SharedAccessApi
import StorageApi
import Transactions
import TransactionsApi
import VoiceInput

@MainActor
private struct ContainerDraftNotificationRouterDeps: DraftNotificationRouterDeps {
    var recurringOccurrences: any RecurringOccurrencesRunning { Container.shared.recurringOccurrencesService() }
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { Container.shared.getRecurringRulesUseCase() }
    var getDraftsUseCase: GetDraftsUseCase { Container.shared.getDraftsUseCase() }
    var getTransactionsUseCase: GetTransactionsUseCase { Container.shared.getTransactionsUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var documentAvailability: DocumentAvailability { Container.shared.cloudSharingStorage().documentAvailability }
}

@MainActor
private struct ContainerAppRootViewModelDeps: AppRootViewModelDeps {
    var documentOpenCoordinator: any DocumentOpenCoordinating { Container.shared.documentOpenCoordinator() }
    var incomingFileCoordinator: any IncomingFileHandling { Container.shared.incomingFileCoordinator() }
    var introGuideStatus: any IntroGuideStatusProviding { Container.shared.introGuideStatus() }
}

@MainActor
private struct ContainerDocumentRecoveryViewModelDeps: DocumentRecoveryViewModelDeps {
    let storage = SharedSpaceStorage.iCloudDrive
    var documentOpenCoordinator: any DocumentOpenCoordinating { Container.shared.documentOpenCoordinator() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var openSharedFileUseCase: OpenSharedFileUseCase { Container.shared.openSharedFileUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }
    var previewCase: DocumentRecoveryPreviewCase? { documentRecoveryPreviewCase }
    var newFileSavedPreviewURL: URL? { DevToolsEntryPoints.newFileSavedPreviewURL }

    func clearNewFileSavedPreview() {
        DevToolsEntryPoints.clearNewFileSavedPreview()
    }
}

private struct ContainerCoordinatorDeps: AppDocumentOpenCoordinatorDeps {
    var automergeStore: any AutomergeStoreApi.AutomergeStore { Container.shared.automergeStore() }
    var cloudSharing: CloudSharingConfigurable { Container.shared.cloudSharingStorage() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var forcedSituation: DocumentRecoverySituation? { documentRecoveryPreviewCase?.situation }
}

/// From `--ui-recovery-case` (screenshot UI tests); `nil` in normal launches.
private var documentRecoveryPreviewCase: DocumentRecoveryPreviewCase? {
    UITestLaunchConfigurator.recoveryCaseName.flatMap(DocumentRecoveryPreviewCase.init(rawValue:))
}

extension Container {
    /// Opens a Siri draft or a recurring reminder's occurrence when its notification is tapped; set
    /// as the notification delegate at launch. Registered here: it uses Transactions and VoiceInput.
    public var draftNotificationRouter: Factory<DraftNotificationRouter> {
        self { MainActor.assumeIsolated { DraftNotificationRouter(deps: ContainerDraftNotificationRouterDeps()) } }
            .singleton
    }

    var documentOpenCoordinator: Factory<AppDocumentOpenCoordinator> {
        self { MainActor.assumeIsolated { AppDocumentOpenCoordinator(deps: ContainerCoordinatorDeps()) } }
            .singleton
    }

    /// The state of the blocking recovery screen, which the app's root watches.
    var documentRecoveryViewModel: Factory<DocumentRecoveryViewModel> {
        self { MainActor.assumeIsolated { DocumentRecoveryViewModel(deps: ContainerDocumentRecoveryViewModelDeps()) } }
            .singleton
    }

    public var appRootViewFactory: Factory<AppRootViewFactory> {
        self {
            MainActor.assumeIsolated {
                AppRootViewFactory(
                    deps: ContainerAppRootViewModelDeps(),
                    recovery: self.documentRecoveryViewModel(),
                    sharedAccessViewsFactory: self.sharedAccessViewsFactory(),
                    introGuideViewsFactory: self.introGuideViewsFactory()
                )
            }
        }
        .singleton
    }

    public var appLaunchTasks: Factory<AppLaunchTasks> {
        self {
            MainActor.assumeIsolated {
                AppLaunchTasks(
                    appLockController: self.appLockController(),
                    analyticsConsentController: self.analyticsConsentController(),
                    featureTipsController: self.featureTipsController(),
                    donationService: self.donationService(),
                    hydrationService: self.localStoreHydrationService(),
                    setupDefaultCurrencyIfNeededUseCase: self.setupDefaultCurrencyIfNeededUseCase(),
                    documentOpenCoordinator: self.documentOpenCoordinator(),
                    refreshCurrencyRatesIfNeededUseCase: self.refreshCurrencyRatesIfNeededUseCase(),
                    pinAccountCurrenciesUseCase: self.pinAccountCurrenciesUseCase(),
                    fixtureLoader: self.fixtureLoader(),
                    notificationAuthorization: self.notificationAuthorization(),
                    siriVoiceEntryProcessor: self.siriVoiceEntryProcessor(),
                    recurringOccurrences: self.recurringOccurrencesService(),
                    recurringReminders: self.recurringReminderScheduler(),
                    draftBadge: self.draftBadgeUpdater(),
                    launchFixtureName: UITestLaunchConfigurator.fixtureName
                )
            }
        }
        .singleton
    }
}
