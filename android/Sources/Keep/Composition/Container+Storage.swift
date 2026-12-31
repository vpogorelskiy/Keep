import Analytics
import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import CoreUtilities
import DocumentFileStorage
import FactoryKit
import Foundation
import LocalFileStorage
import SQLiteStore
import StorageApi

// Storage wiring of Android's composition root (ADR 0084); iOS has Integration's `Container+StorageRegistration`.
// Features see only the keys in StorageApi. Keep the two in step when a storage key is added.
extension Container {
    // MARK: - Concrete stores

    var automergeStoreImpl: Factory<AutomergeStoreImpl> {
        self {
            AutomergeStoreImpl(
                analytics: self.analyticsService(),
                fileProvider: self.spaceFileProvider()
            )
        }
        .singleton
    }

    /// The space file in the app's own storage.
    var localSpaceFileProvider: Factory<LocalSpaceFileProvider> {
        self { LocalSpaceFileProvider() }.singleton
    }

    var documentAccess: Factory<DocumentAccess> {
        self { AndroidDocumentAccess() }.singleton
    }

    /// Where the space file lives: a document the user picked, or the app's own storage (ADR 0086).
    var spaceFileProvider: Factory<DocumentSpaceFileProvider> {
        self {
            DocumentSpaceFileProvider(
                localProvider: self.localSpaceFileProvider(),
                access: self.documentAccess(),
                workingCopyDirectory: URL.applicationSupportDirectory
                    .appendingPathComponent("SharedDocuments", isDirectory: true),
                userDefaultsStorage: self.userDefaultsStorage()
            )
        }
        .singleton
    }

    /// A file that can't be opened is replaced with an empty store, which the hydration then fills from the
    /// document.
    var localStore: Factory<LocalStore> {
        self {
            do {
                // Android doesn't create the app's support directory on its own.
                try FileManager.default.createDirectory(
                    at: LocalStore.defaultURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true
                )
                return try LocalStore.open()
            } catch {
                Logger.shared.error("[LocalStore] could not create the store even after starting over: \(error)")
                fatalError("LocalStore failed: \(error)")
            }
        }
        .singleton
    }

    /// Holds repository writes until the launch open of the document has a result.
    var syncWriteGate: Factory<SyncWriteGate> {
        self { SyncWriteGate(access: .holding) }.singleton
    }

    var localStoreHydrationService: Factory<LocalStoreHydrationService> {
        self {
            // The service is @MainActor; the launch tasks resolve it from the main actor.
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

// MARK: - AutoRegistering

/// Registers the implementations before the first resolve on the container.
extension Container: @retroactive AutoRegistering {
    public func autoRegister() {
        registerDocumentStorage()
        registerLedgerRepositories()
        registerFeatureRepositories()
        registerAnalytics()
        registerAppLock()
    }
}

// MARK: - Private Methods

private extension Container {
    func registerDocumentStorage() {
        syncableStorage.register { self.automergeStoreImpl() }
        cloudSharingStorage.register { self.automergeStoreImpl() }
        spaceFileInspector.register {
            DocumentSpaceFileInspector(
                fileProvider: self.spaceFileProvider(),
                access: self.documentAccess(),
                userDefaultsStorage: self.userDefaultsStorage()
            ) { AutomergeStoreImpl.spaceFileContent(of: $0) }
        }
        documentRecovery.register {
            MainActor.assumeIsolated {
                DocumentRecoveryService(
                    deps: AndroidDocumentRecoveryDeps(
                        store: self.localStore(),
                        documentRebuilding: self.automergeStoreImpl(),
                        cloudSharing: self.cloudSharingStorage(),
                        writeGate: self.syncWriteGate()
                    )
                )
            }
        }
    }

    /// The ledger: accounts, categories, transactions and their tags.
    func registerLedgerRepositories() {
        accountRepository.register {
            AccountRepositorySQLiteImpl(
                store: self.localStore(),
                automergeStorage: self.syncableStorage(),
                analytics: self.analyticsService(),
                writeGate: self.syncWriteGate()
            )
        }
        categoryRepository.register {
            CategoryRepositorySQLiteImpl(
                store: self.localStore(),
                automergeStorage: self.syncableStorage(),
                analytics: self.analyticsService(),
                writeGate: self.syncWriteGate()
            )
        }
        transactionRepository.register {
            TransactionRepositorySQLiteImpl(
                store: self.localStore(),
                automergeStorage: self.syncableStorage(),
                analytics: self.analyticsService(),
                writeGate: self.syncWriteGate()
            )
        }
        tagRepository.register {
            TagRepositorySQLiteImpl(
                store: self.localStore(),
                automergeStorage: self.syncableStorage(),
                writeGate: self.syncWriteGate()
            )
        }
    }

    /// Budgets, Apple Pay merchant mappings, recurring rules and reminders, favorites, drafts.
    func registerFeatureRepositories() {
        budgetLineRepository.register {
            BudgetLineRepositorySQLiteImpl(
                store: self.localStore(),
                automergeStorage: self.syncableStorage(),
                analytics: self.analyticsService(),
                writeGate: self.syncWriteGate()
            )
        }
        merchantCategoryRepository.register {
            MerchantCategoryRepositorySQLiteImpl(
                store: self.localStore(),
                automergeStorage: self.syncableStorage(),
                analytics: self.analyticsService(),
                writeGate: self.syncWriteGate()
            )
        }
        recurringRuleRepository.register {
            RecurringRuleRepositorySQLiteImpl(
                store: self.localStore(),
                automergeStorage: self.syncableStorage(),
                writeGate: self.syncWriteGate()
            )
        }
        recurringReminderRepository.register { RecurringReminderRepositorySQLiteImpl(store: self.localStore()) }
        favoriteRepository.register {
            FavoriteRepositorySQLiteImpl(
                store: self.localStore(),
                analytics: self.analyticsService()
            )
        }
        draftRepository.register { DraftRepositorySQLiteImpl(store: self.localStore()) }
    }
}

private struct AndroidDocumentRecoveryDeps: DocumentRecoveryServiceDeps {
    let store: LocalStore
    let documentRebuilding: DocumentRebuilding
    let cloudSharing: CloudSharingConfigurable
    let writeGate: SyncWriteGate
}
