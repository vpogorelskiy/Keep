import Analytics
import FactoryKit
import SQLiteStore
import StorageApi

extension Container {
    var localStoreHydrationService: Factory<LocalStoreHydrationService> {
        self {
            // The service is @MainActor; Factory resolves it from the main thread at launch.
            MainActor.assumeIsolated {
                LocalStoreHydrationService(
                    store: self.localStore(),
                    automergeStorage: self.syncableStorage(),
                    cloudSharing: self.cloudSharingStorage(),
                    analytics: self.analyticsService(),
                    categoryRepository: self.categoryRepository(),
                    accountRepository: self.accountRepository(),
                    transactionRepository: self.transactionRepository(),
                    favoriteRepository: self.favoriteRepository(),
                    budgetLineRepository: self.budgetLineRepository(),
                    merchantCategoryRepository: self.merchantCategoryRepository(),
                    writeGate: self.syncWriteGate()
                )
            }
        }
        .singleton
    }
}
