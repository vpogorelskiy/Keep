import CoreDomain
import FactoryKit

// The storage keys features resolve. Implementations (SQLiteStore, AutomergeStore) are registered by the
// composition root (`registerStorage()` in Integration), which Factory runs before the first resolve on
// `Container.shared` through `AutoRegistering`. In a process without the composition root (a feature's
// unit tests or previews) these keys stop at `unregisteredStorageKey(_:)`: register a mock there.
public extension Container {
    // MARK: - Repositories

    var accountRepository: Factory<AccountRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    var categoryRepository: Factory<CategoryRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// The budget plan's lines.
    var budgetLineRepository: Factory<BudgetLineRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// Apple Pay merchant → category mappings.
    var merchantCategoryRepository: Factory<MerchantCategoryRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    var favoriteRepository: Factory<FavoriteRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// Drafts waiting for review; local-only (ADR 0037).
    var draftRepository: Factory<DraftRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// Recurring rules: private ones local-only, shared ones synced through the document.
    var recurringRuleRepository: Factory<RecurringRuleRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// Reminder settings per recurring rule, kept on this device only.
    var recurringReminderRepository: Factory<RecurringReminderRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    var tagRepository: Factory<TagRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    var transactionRepository: Factory<TransactionRepository> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    // MARK: - Document

    /// The synced document (one `AutomergeStoreImpl` behind this key and `cloudSharingStorage`).
    var syncableStorage: Factory<SyncableStorageProtocol> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    var cloudSharingStorage: Factory<CloudSharingConfigurable> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// Reads an incoming space file's iCloud details and content without opening it as the store.
    var spaceFileInspector: Factory<SpaceFileInspecting> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// Rebuilds the document from the local store and manages snapshots.
    var documentRecovery: Factory<DocumentRecovering> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    #if ALLOW_IAP_BYPASS
    // MARK: - Developer diagnostics

    /// Read-only facts about the open document for the Data Store Inspector (developer builds only).
    var documentDiagnostics: Factory<DocumentDiagnosticsProviding> {
        self { unregisteredStorageKey(#function) }.singleton
    }

    /// Read-only facts and content checksums of the local store for the Data Store Inspector
    /// (developer builds only).
    var localStoreDiagnostics: Factory<LocalStoreDiagnosticsProviding> {
        self { unregisteredStorageKey(#function) }.singleton
    }
    #endif
}

/// Stops on a storage key nobody registered. The app registers every key before its first resolve, so
/// reaching this is a wiring mistake: a feature test or preview that needs a mock, or an entry point that
/// doesn't link the composition root.
private func unregisteredStorageKey(_ key: String) -> Never {
    fatalError("Storage key '\(key)' is not registered: the composition root registers it (registerStorage()); tests and previews register a mock")
}
