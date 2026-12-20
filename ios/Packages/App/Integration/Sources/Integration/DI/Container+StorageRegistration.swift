import Analytics
import AppleFileStorage
import AppUI
import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import CoreUtilities
import DevTools
import FactoryKit
import Foundation
import SQLiteStore
import StorageApi

// Storage wiring of the composition root. Features see only the keys in StorageApi
// (`Container+StorageApi.swift`); the concrete stores below are internal to Integration.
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

    /// Where the space file lives: the sandbox and iCloud Drive.
    ///
    /// Another storage provider, such as Google Drive, is chosen here (ADR 0073).
    var spaceFileProvider: Factory<AppleSpaceFileProvider> {
        self { AppleSpaceFileProvider() }.singleton
    }

    var automergeStore: Factory<any AutomergeStoreApi.AutomergeStore> {
        self { self.automergeStoreImpl() }.singleton
    }

    /// The local query store (`LocalStore`, ADR 0039). A file that can't be opened is replaced with an
    /// empty store, which the hydration then fills from the document.
    var localStore: Factory<LocalStore> {
        self {
            do {
                return try LocalStore.open()
            } catch {
                // Not tracked: the app stops right below, and the crash report carries the error.
                Logger.shared.error("[LocalStore] could not create the store even after starting over: \(error)")
                fatalError("LocalStore failed: \(error)")
            }
        }
        .singleton
    }

    /// Serializes repository writes with rehydrations of the local store and enforces that writes only happen
    /// with a valid document (see `SyncWriteGate`). Holds writes until the launch open has a result.
    var syncWriteGate: Factory<SyncWriteGate> {
        self { SyncWriteGate(access: .holding) }
            .singleton
    }

    // MARK: - Registration

    /// Registers the implementations behind every StorageApi key. Runs from `autoRegister()`, before the
    /// first resolve on the container, whatever starts the process: the app, a Siri or Apple Pay intent,
    /// a UI-test launch or a unit test. Runs again after `Container.shared.reset()`.
    func registerStorage() {
        registerDocumentStorage()
        registerLedgerRepositories()
        registerFeatureRepositories()
    }
}

// MARK: - AutoRegistering

/// The only `AutoRegistering` conformance of `Container` (Factory allows one).
extension Container: @retroactive AutoRegistering {
    public func autoRegister() {
        registerStorage()
        appUIDeps.register { ContainerAppUIDeps() }
        devToolsDeps.register { MainActor.assumeIsolated { ContainerDevToolsDeps() } }
    }
}

// MARK: - Private Methods

private extension Container {
    func registerDocumentStorage() {
        syncableStorage.register { self.automergeStoreImpl() }
        cloudSharingStorage.register { self.automergeStoreImpl() }
        spaceFileInspector.register {
            SpaceFileInspector(fileProvider: self.spaceFileProvider()) { AutomergeStoreImpl.spaceFileContent(of: $0) }
        }
        #if ALLOW_IAP_BYPASS
        documentDiagnostics.register { self.automergeStoreImpl() }
        localStoreDiagnostics.register { self.localStore() }
        #endif
        documentRecovery.register {
            MainActor.assumeIsolated {
                DocumentRecoveryService(
                    deps: DocumentRecoveryDeps(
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

private struct DocumentRecoveryDeps: DocumentRecoveryServiceDeps {
    let store: LocalStore
    let documentRebuilding: DocumentRebuilding
    let cloudSharing: CloudSharingConfigurable
    let writeGate: SyncWriteGate
}
