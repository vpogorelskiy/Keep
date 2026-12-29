import Analytics
import Assets
import CoreUI
import CoreUtilities
import FactoryKit
import Foundation
import SettingsApi
import SharedAccess
import SharedAccessApi
import StorageApi

/// Incoming files need storage (inspection, counts, sync) and the launch hydration.
@MainActor
private struct ContainerIncomingFileCoordinatorDeps: IncomingFileCoordinatorDeps {
    let storage = SharedSpaceStorage.iCloudDrive
    let appStoreURL = AppLinks.appStore
    var spaceFileInspector: SpaceFileInspecting { sharedAccessPreviewCase?.inspector ?? Container.shared.spaceFileInspector() }
    var openSharedFileUseCase: OpenSharedFileUseCase { Container.shared.openSharedFileUseCase() }
    var openSpaceCopyUseCase: OpenSpaceCopyUseCase { Container.shared.openSpaceCopyUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }

    func localData() async -> LocalDataImpact {
        if let sharedAccessPreviewCase { return sharedAccessPreviewCase.localData }
        await Container.shared.localStoreHydrationService().waitUntilHydrated()
        do {
            let transactions = try await Container.shared.transactionRepository().countTransactions()
            let accounts = try await Container.shared.accountRepository().getAccounts()
            return LocalDataImpact(transactions: transactions, accounts: accounts.count)
        } catch {
            // The sheet still warns that the data is replaced, without numbers.
            Logger.shared.error("Incoming file: can't count the data on this device: \(error)")
            return .unknown
        }
    }

    func syncNow() async {
        do {
            try await Container.shared.syncableStorage().syncNow()
        } catch {
            Logger.shared.warning("Incoming file: syncing the space that is already open failed: \(error)")
        }
    }
}

/// The Shared access screen needs storage, the network state, and the incoming-file flow.
@MainActor
private struct ContainerSharedAccessViewModelDeps: SharedAccessViewModelDeps {
    let storage = SharedSpaceStorage.iCloudDrive
    var spaceFileInspector: SpaceFileInspecting { sharedAccessPreviewCase?.inspector ?? Container.shared.spaceFileInspector() }
    var cloudSharing: CloudSharingConfigurable { Container.shared.cloudSharingStorage() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { Container.shared.configureCloudSharingUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }

    func syncStatusUpdates() -> AsyncStream<SyncStatus> {
        sharedAccessPreviewCase?.syncStatusUpdates()
            ?? Container.shared.syncableStorage().syncStatusUpdates()
    }

    func isOnlineUpdates() -> AsyncStream<Bool> {
        sharedAccessPreviewCase?.isOnlineUpdates()
            ?? Container.shared.connectivityService().onlineUpdates()
    }

    func iCloudFolderURL() async -> URL? {
        await Task.detached(priority: .userInitiated) { AutomergeUbiquityPaths.ubiquityDocumentsDirectory() }.value
    }

    func openIncomingFile(_ url: URL) {
        Container.shared.incomingFileCoordinator().handle(url: url)
    }
}

/// From `--ui-shared-access-case` (UI and screenshot tests); `nil` in normal launches.
var sharedAccessPreviewCase: SharedAccessPreviewCase? {
    UITestLaunchConfigurator.sharedAccessCaseName.flatMap(SharedAccessPreviewCase.init(rawValue:))
}

extension Container {
    var incomingFileCoordinator: Factory<IncomingFileCoordinator> {
        self {
            MainActor.assumeIsolated {
                IncomingFileCoordinator(deps: ContainerIncomingFileCoordinatorDeps())
            }
        }
        .singleton
    }

    var incomingFileHandler: Factory<IncomingFileHandling> {
        self { MainActor.assumeIsolated { self.incomingFileCoordinator() } }
            .singleton
    }

    /// Shared access needs the network state and the incoming-file flow, which is registered here too.
    var sharedAccessViewsFactory: Factory<SharedAccessViewsFactory> {
        self {
            MainActor.assumeIsolated {
                SharedAccessViewsFactoryImpl(
                    deps: ContainerSharedAccessViewModelDeps(),
                    incomingFiles: self.incomingFileCoordinator(),
                    recovery: self.documentRecoveryViewModel()
                )
            }
        }
        .singleton
    }
}
