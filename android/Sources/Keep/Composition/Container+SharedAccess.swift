import Analytics
import CoreUtilities
import FactoryKit
import Foundation
import SettingsApi
import SharedAccess
import SharedAccessApi
import StorageApi

// Shared Access wiring of Android's composition root (ADR 0084); iOS has Integration's `Container+SharedAccess`.
extension Container {
    /// Opens the space file and says when the recovery screen is needed.
    var documentOpener: Factory<DocumentOpener> {
        self { MainActor.assumeIsolated { DocumentOpener() } }.singleton
    }

    /// The state of the blocking recovery screen, which `MainTabView` watches.
    var documentRecoveryViewModel: Factory<DocumentRecoveryViewModel> {
        self { MainActor.assumeIsolated { DocumentRecoveryViewModel(deps: AndroidDocumentRecoveryViewModelDeps()) } }
            .singleton
    }

    var connectivityService: Factory<ConnectivityService> {
        self { AndroidConnectivityService() }.singleton
    }

    /// Handles a `.keep` file the user picked, until its sheet is closed.
    var incomingFileCoordinator: Factory<IncomingFileCoordinator> {
        self {
            MainActor.assumeIsolated { IncomingFileCoordinator(deps: AndroidIncomingFileCoordinatorDeps()) }
        }
        .singleton
    }

    var sharedAccessViewsFactory: Factory<SharedAccessViewsFactory> {
        self {
            MainActor.assumeIsolated {
                SharedAccessViewsFactoryImpl(
                    deps: AndroidSharedAccessViewModelDeps(),
                    incomingFiles: self.incomingFileCoordinator(),
                    recovery: self.documentRecoveryViewModel()
                )
            }
        }
        .singleton
    }
}

@MainActor
private struct AndroidIncomingFileCoordinatorDeps: IncomingFileCoordinatorDeps {
    let storage = SharedSpaceStorage.pickedFile
    var appStoreURL: URL { AndroidAppLinks.googlePlay }
    var spaceFileInspector: SpaceFileInspecting { Container.shared.spaceFileInspector() }
    var openSharedFileUseCase: OpenSharedFileUseCase { Container.shared.openSharedFileUseCase() }
    var openSpaceCopyUseCase: OpenSpaceCopyUseCase { Container.shared.openSpaceCopyUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }

    func localData() async -> LocalDataImpact {
        await Container.shared.localStoreHydrationService().waitUntilHydrated()
        do {
            let transactions = try await Container.shared.transactionRepository().countTransactions()
            let accounts = try await Container.shared.accountRepository().getAccounts()
            return LocalDataImpact(transactions: transactions, accounts: accounts.count)
        } catch {
            // The sheet still warns that the data is replaced, without numbers.
            Logger.shared.error("[IncomingFile] can't count the data on this device: \(error)")
            return .unknown
        }
    }

    func syncNow() async {
        do {
            try await Container.shared.syncableStorage().syncNow()
        } catch {
            Logger.shared.warning("[IncomingFile] syncing the space that is already open failed: \(error)")
        }
    }
}

@MainActor
private struct AndroidSharedAccessViewModelDeps: SharedAccessViewModelDeps {
    let storage = SharedSpaceStorage.pickedFile
    var spaceFileInspector: SpaceFileInspecting { Container.shared.spaceFileInspector() }
    var cloudSharing: CloudSharingConfigurable { Container.shared.cloudSharingStorage() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var configureCloudSharingUseCase: ConfigureCloudSharingUseCase { Container.shared.configureCloudSharingUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }

    func syncStatusUpdates() -> AsyncStream<SyncStatus> {
        Container.shared.syncableStorage().syncStatusUpdates()
    }

    func isOnlineUpdates() -> AsyncStream<Bool> {
        Container.shared.connectivityService().onlineUpdates()
    }

    /// The app has no folder of its own in another app's storage.
    func iCloudFolderURL() async -> URL? { nil }

    func openIncomingFile(_ url: URL) {
        Container.shared.incomingFileCoordinator().handle(url: url)
    }
}

@MainActor
private struct AndroidDocumentRecoveryViewModelDeps: DocumentRecoveryViewModelDeps {
    let storage = SharedSpaceStorage.pickedFile
    /// For screenshots of the iOS app only.
    let previewCase: DocumentRecoveryPreviewCase? = nil
    /// The developer tools aren't on Android.
    let newFileSavedPreviewURL: URL? = nil
    var documentOpenCoordinator: any DocumentOpenCoordinating { Container.shared.documentOpener() }
    var documentRecovery: DocumentRecovering { Container.shared.documentRecovery() }
    var openSharedFileUseCase: OpenSharedFileUseCase { Container.shared.openSharedFileUseCase() }
    var analytics: any AnalyticsService { Container.shared.analyticsService() }

    func clearNewFileSavedPreview() {}
}

private enum AndroidAppLinks {
    /// The app on Google Play. The id is `PRODUCT_BUNDLE_IDENTIFIER` in `android/Skip.env`.
    static var googlePlay: URL {
        URL(string: "https://play.google.com/store/apps/details?id=com.vpogorelskiy.keep")!
    }
}
