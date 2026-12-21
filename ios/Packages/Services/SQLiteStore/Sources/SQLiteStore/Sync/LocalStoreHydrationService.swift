import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import CoreUtilities
import Foundation
import GRDB
import StorageApi

/// Keeps the local store in step with the document.
///
/// It fills the store when it's empty, applies merged changes, rebuilds it after a failed write, and
/// drives `SyncWriteGate` from the document's availability. A full rebuild is one store transaction, and
/// balances and used tags need no extra pass because they're computed in SQL.
@MainActor
public final class LocalStoreHydrationService {
    // MARK: - Public Variables

    /// Emits once the store reflects a change of the document.
    ///
    /// It emits after each hydration pass (`.all`, also when another file was opened), after each merged
    /// external change (what it touched, or `.all` when the store was rebuilt) and after a rebuild that
    /// follows a failed write (`.all`). The store's own repository writes aren't reported. It emits on the
    /// main actor.
    public var storeChangesPublisher: AnyPublisher<DocumentChanges, Never> {
        storeChangesSubject.eraseToAnyPublisher()
    }

    // MARK: - Constructors

    public init(
        store: LocalStore,
        automergeStorage: SyncableStorageProtocol,
        cloudSharing: CloudSharingConfigurable? = nil,
        analytics: any AnalyticsService,
        categoryRepository: CategoryRepository,
        accountRepository: AccountRepository,
        transactionRepository: TransactionRepository,
        favoriteRepository: FavoriteRepository,
        budgetLineRepository: BudgetLineRepository,
        merchantCategoryRepository: MerchantCategoryRepository,
        writeGate: SyncWriteGate = SyncWriteGate(),
        userDefaults: UserDefaultsStorageProtocol = UserDefaultsStorage(),
        preferredLanguages: @escaping @Sendable () -> [String] = { Locale.preferredLanguages }
    ) {
        self.store = store
        self.automergeStorage = automergeStorage
        self.cloudSharing = cloudSharing
        self.analytics = analytics
        self.categoryRepository = categoryRepository
        self.accountRepository = accountRepository
        self.transactionRepository = transactionRepository
        self.favoriteRepository = favoriteRepository
        self.budgetLineRepository = budgetLineRepository
        self.merchantCategoryRepository = merchantCategoryRepository
        self.writeGate = writeGate
        self.userDefaults = userDefaults
        self.preferredLanguages = preferredLanguages
    }

    // MARK: - Public Methods

    /// Starts keeping the store in step with the document.
    ///
    /// It hydrates whenever the document becomes available, applies external changes, rebuilds after a
    /// failed write, and holds or refuses repository writes while there is no valid document. Call once at
    /// launch, before the document starts opening, so its first `.available` is not missed. Later calls do
    /// nothing.
    public func start() async {
        guard !isStarted else { return }
        isStarted = true

        cloudSharing?.documentAvailabilityPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] availability in
                guard let self else { return }
                let previousTask = availabilityTask
                availabilityTask = Task { [weak self] in
                    await previousTask?.value
                    await self?.availabilityDidChange(availability)
                }
            }
            .store(in: &cancellables)

        cloudSharing?.externalChangesPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] changes in
                guard let self else { return }
                Task { [weak self] in
                    await self?.applyExternalChanges(changes)
                }
            }
            .store(in: &cancellables)

        // A failed repository write leaves the store out of step with the document: rebuild it.
        await writeGate.setResyncHandler { [weak self] in
            Task { @MainActor [weak self] in
                await self?.resyncAfterFailedWrite()
            }
        }
    }

    /// Returns once the first hydration pass after launch has finished, or right away if it already has.
    ///
    /// It lets launch-time work that writes data, such as UI-test fixtures, run after hydration.
    public func waitUntilHydrated() async {
        guard !hasHydratedSubject.value else { return }
        var subscription: AnyCancellable?
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            subscription = hasHydratedSubject
                .first { $0 }
                .sink { _ in continuation.resume() }
        }
        subscription?.cancel()
    }

    /// Returns once launch-time work may read and write the store.
    ///
    /// That is after the first hydration pass, or while the document is unavailable. No hydration comes
    /// until it opens, and `SyncWriteGate` already refuses document writes, so only local-only data such as
    /// private drafts changes. While the first open runs it keeps waiting; a retry after a failed open
    /// doesn't, because the gate keeps refusing during it too. It returns early when the calling task is
    /// cancelled, so callers check `Task.isCancelled` afterwards.
    public func waitUntilHydratedOrUnavailable() async {
        #if canImport(Combine)
        let isReady = hasHydratedSubject
            .combineLatest(isUnavailableSubject)
            .map { hasHydrated, isUnavailable in hasHydrated || isUnavailable }
        // Combine's `AsyncPublisher` ends its iteration when the task is cancelled, so the wait does too.
        // (Spelled out: GRDB also adds a `values` to publishers.)
        for await ready in AsyncPublisher(isReady) where ready {
            return
        }
        #else
        // OpenCombine has neither `combineLatest` nor `AsyncPublisher`. The stream ends when the task is cancelled.
        let (changes, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        let hydrated = hasHydratedSubject.sink { _ in continuation.yield() }
        let unavailable = isUnavailableSubject.sink { _ in continuation.yield() }
        defer {
            hydrated.cancel()
            unavailable.cancel()
        }
        for await _ in changes where hasHydratedSubject.value || isUnavailableSubject.value {
            return
        }
        #endif
    }

    /// Brings the store up to date with the document, lets held writes through, then seeds default
    /// categories and accounts on first launch.
    ///
    /// The store gets a full rebuild when its synced tables are empty, otherwise the changes made since it
    /// last matched the document. Writes are released before seeding because seeding writes through the
    /// gate itself.
    public func hydrateIfNeeded() async {
        Logger.shared.info("[LocalStoreHydration] hydrateIfNeeded() starting")
        do {
            let empty = await isStoreEmpty()
            Logger.shared.info("[LocalStoreHydration] store empty: \(empty)")
            if empty {
                let version = cloudSharing?.documentVersion
                do {
                    try await writeGate.exclusively { try await hydrateAll() }
                } catch {
                    // Writes open below, so the store may not be empty at the next launch. Forget the
                    // reflected heads so that launch rebuilds fully instead of applying changes since
                    // versions this store never got.
                    cloudSharing?.markReflected(Data())
                    throw error
                }
                if let version {
                    cloudSharing?.markReflected(version)
                }
                Logger.shared.info("[LocalStoreHydration] full hydration complete")
            } else if let changes = cloudSharing?.changesSinceLastReflected() {
                Logger.shared.info("[LocalStoreHydration] applying what changed since the store last matched the document")
                await applyExternalChanges(changes)
            }
        } catch {
            Logger.shared.error("[LocalStoreHydration] hydration failed: \(error)")
            analytics.trackError(layer: .localStore, error: error, operation: .migrate)
        }
        await writeGate.open()
        do {
            try await seedDefaultDataIfNeeded()
            Logger.shared.info("[LocalStoreHydration] hydrateIfNeeded() complete")
        } catch {
            Logger.shared.error("[LocalStoreHydration] seeding default data failed: \(error)")
            analytics.trackError(layer: .localStore, error: error, operation: .migrate)
        }
        hasHydratedSubject.send(true)
        storeChangesSubject.send(.all)
    }

    /// Rebuilds the store from the document (external file merges, data erase).
    /// - Returns: false when the document couldn't be read and the store kept its current data.
    @discardableResult
    public func rehydrateFromAutomerge() async -> Bool {
        var succeeded = true
        do {
            Logger.shared.info("[LocalStoreHydration] rebuilding from the document")
            try await writeGate.exclusively {
                // Read first: if the document can't be read, the store keeps its data.
                let snapshot = try await readDocument()
                try await replaceSyncedData(with: snapshot)
            }
        } catch {
            Logger.shared.error("[LocalStoreHydration] rebuild failed: \(error)")
            analytics.trackError(layer: .localStore, error: error, operation: .migrate)
            succeeded = false
        }
        await refreshAllRepositories()
        return succeeded
    }

    /// Brings the store up to date with an external change, re-reading only the entities it touched.
    ///
    /// It falls back to a full rebuild when the change is unknown (`.all`), when an incremental update
    /// can't match a full one (see `LocalStoreChangeApplier`), or when it fails.
    ///
    /// - Returns: true when the change was applied incrementally, false after a full rebuild.
    @discardableResult
    public func applyExternalChanges(_ changes: DocumentChanges) async -> Bool {
        // Read before the document is, so a merge landing during the apply isn't recorded as applied.
        let version = cloudSharing?.documentVersion
        let result = await apply(changes)
        if result.isUpToDate, let version {
            cloudSharing?.markReflected(version)
        }
        storeChangesSubject.send(result.wasIncremental ? changes : .all)
        return result.wasIncremental
    }

    /// Seeds default categories and accounts, skipping any whose ids already exist in the document.
    ///
    /// Defaults the user deleted earlier are restored: their tombstones are removed first, so the
    /// document accepts them again. Tombstones of other entities, such as transactions, are kept.
    public func seedDefaultData() async throws {
        let languages = seedLanguages()
        let currency = userDefaults.defaultCurrencyId
        Logger.shared.info("[LocalStoreHydration] seedDefaultData: languages=\(languages), currency=\(currency)")

        // A failed read must not look like "no categories yet": that would restore and overwrite every
        // default. The error reaches the caller (Settings shows its "couldn't add" alert).
        let existingCategories: [SpendingCategory] = try await automergeStorage.fetchAll(type: SpendingCategory.self)
        let existingCategoryIds = Set(existingCategories.map(\.id))
        let categorySeeds = try Self.loadSeeds([CategorySeed].self, resource: Constants.categoriesResource)
        saveDefaultCategoryOrderIfNeeded(categorySeeds)
        let categories = Self.parentsFirst(categorySeeds)
            .filter { !existingCategoryIds.contains($0.id) }
            .map { $0.toCategory(languages: languages) }
        try await automergeStorage.restoreDeleted(ids: categories.map(\.id), type: SpendingCategory.self)
        try await categoryRepository.createCategories(categories)
        Logger.shared.info("Seeded \(categories.count) default categories (skipped \(categorySeeds.count - categories.count))")

        let existingAccounts: [Account] = try await automergeStorage.fetchAll(type: Account.self)
        let existingAccountIds = Set(existingAccounts.map(\.id))
        let accountSeeds = try Self.loadSeeds([AccountSeed].self, resource: Constants.accountsResource)
        let accounts = accountSeeds
            .filter { !existingAccountIds.contains($0.id) }
            .map { $0.toAccount(languages: languages, currencyCode: currency) }
        try await automergeStorage.restoreDeleted(ids: accounts.map(\.id), type: Account.self)
        try await accountRepository.createAccounts(accounts)
        Logger.shared.info("Seeded \(accounts.count) default accounts (skipped \(accountSeeds.count - accounts.count))")
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let automergeStorage: SyncableStorageProtocol
    private let cloudSharing: CloudSharingConfigurable?
    private let analytics: any AnalyticsService
    private let categoryRepository: CategoryRepository
    private let accountRepository: AccountRepository
    private let transactionRepository: TransactionRepository
    private let favoriteRepository: FavoriteRepository
    private let budgetLineRepository: BudgetLineRepository
    private let merchantCategoryRepository: MerchantCategoryRepository
    private let writeGate: SyncWriteGate
    private var userDefaults: UserDefaultsStorageProtocol
    private let preferredLanguages: @Sendable () -> [String]
    private var isStarted = false
    /// The last availability change being handled, so changes are handled in order.
    private var availabilityTask: Task<Void, Never>?
    private let hasHydratedSubject = CurrentValueSubject<Bool, Never>(false)
    /// True once the gate refuses writes because the document is unavailable, until it is available
    /// (a retry keeps it, like the gate).
    private let isUnavailableSubject = CurrentValueSubject<Bool, Never>(false)
    private let storeChangesSubject = PassthroughSubject<DocumentChanges, Never>()
    private var cancellables: Set<AnyCancellable> = []

    // MARK: - Constants

    private enum Constants {
        static let categoriesResource = "DefaultCategories"
        static let accountsResource = "DefaultAccounts"
    }
}

// MARK: - DefaultDataSeeding

extension LocalStoreHydrationService: DefaultDataSeeding {}

// MARK: - Private Methods

private extension LocalStoreHydrationService {
    /// Everything the store is rebuilt from, read from the document with references repaired.
    struct DocumentSnapshot: Sendable {
        let transactions: [Transaction]
        let categories: [SpendingCategory]
        let accounts: [Account]
        /// Shared recurring rules. They reference accounts and categories but aren't repaired: a rule
        /// whose account is gone stays listed, and generating its occurrences decides what to do.
        let recurringRules: [RecurringRule]
        /// Not repaired: a line whose category is missing stays, and the Budgets feature hides it.
        let budgetLines: [BudgetLine]
        /// Not repaired: a mapping whose category is missing stays and reads as no mapping.
        let merchantCategories: [MerchantCategory]
    }

    /// Budget lines and merchant categories don't count: a store holding only those still needs its
    /// first fill (and the default categories and accounts).
    func isStoreEmpty() async -> Bool {
        do {
            return try await store.writer.read { db in
                try TransactionRecord.fetchCount(db) == 0
                    && CategoryRecord.fetchCount(db) == 0
                    && AccountRecord.fetchCount(db) == 0
            }
        } catch {
            Logger.shared.error("[LocalStoreHydration] failed to count stored entities: \(error)")
            return true
        }
    }

    /// The first fill of an empty store; it also gives the store favorites (see `replaceSyncedData`).
    func hydrateAll() async throws {
        try await replaceSyncedData(with: try await readDocument(), seedingFavorites: true)
    }

    func readDocument() async throws -> DocumentSnapshot {
        let fetchedTransactions: [Transaction] = try await automergeStorage.fetchAll(type: Transaction.self)
        let categories = ReferenceRepair.repairedCategories(try await automergeStorage.fetchAll(type: SpendingCategory.self))
        let accounts: [Account] = try await automergeStorage.fetchAll(type: Account.self)
        let transactions = ReferenceRepair.repairedTransactions(
            fetchedTransactions,
            accountIds: Set(accounts.map(\.id)),
            categoryIds: Set(categories.map(\.id))
        )
        let recurringRules: [RecurringRule] = try await automergeStorage.fetchAll(type: RecurringRule.self)
        recurringRules.forEach(RecurringRuleRecord.logDroppedSkippedDays(of:))
        let budgetLines: [BudgetLine] = try await automergeStorage.fetchAll(type: BudgetLine.self)
        let merchantCategories: [MerchantCategory] = try await automergeStorage.fetchAll(type: MerchantCategory.self)
        Logger.shared.info("[LocalStoreHydration] read \(fetchedTransactions.count) transactions (\(transactions.count) after repair), \(categories.count) categories, \(accounts.count) accounts, \(recurringRules.count) recurring rules, \(budgetLines.count) budget lines, \(merchantCategories.count) merchant categories")
        return DocumentSnapshot(
            transactions: transactions,
            categories: categories,
            accounts: accounts,
            recurringRules: recurringRules,
            budgetLines: budgetLines,
            merchantCategories: merchantCategories
        )
    }

    /// Replaces every synced table with `snapshot` in one transaction. Favorites, drafts, unused tags,
    /// private recurring rules and reminder settings are this device's own and stay. With `seedingFavorites` (first fill only), a store without favorites
    /// gets them built from the transactions; a later rebuild never brings back deleted favorites.
    func replaceSyncedData(
        with snapshot: DocumentSnapshot,
        seedingFavorites: Bool = false
    ) async throws {
        try await store.writer.write { db in
            _ = try TransactionRecord.deleteAll(db)
            _ = try CategoryRecord.deleteAll(db)
            _ = try AccountRecord.deleteAll(db)
            try RecurringRuleRecord.deleteAll(db, table: .shared)
            for rule in snapshot.recurringRules {
                try RecurringRuleRecord(rule).upsert(into: .shared, db)
            }
            _ = try BudgetLineRecord.deleteAll(db)
            for line in snapshot.budgetLines {
                try BudgetLineRecord.from(line).insert(db)
            }
            _ = try MerchantCategoryRecord.deleteAll(db)
            for mapping in snapshot.merchantCategories {
                try MerchantCategoryRecord.from(mapping).insert(db)
            }
            for account in snapshot.accounts {
                try AccountRecord.from(account).insert(db)
            }
            for category in snapshot.categories {
                try CategoryRecord.from(category).insert(db)
            }
            for transaction in snapshot.transactions {
                try TransactionRecord.write(transaction, in: db)
            }
            if seedingFavorites, try FavoriteRecord.fetchCount(db) == 0 {
                for favorite in FavoriteSeeder.favorites(from: snapshot.transactions) {
                    try FavoriteRecord.from(favorite).insert(db)
                }
            }
        }
    }

    /// Returns false when the change needs a full rebuild instead.
    func applyIncrementally(_ entities: [DocumentCollection: Set<String>]) async throws -> Bool {
        let applier = LocalStoreChangeApplier(store: store, storage: automergeStorage)
        guard case .applied = try await applier.apply(entities) else { return false }
        Logger.shared.info("[LocalStoreHydration] applied external change: \(entities.mapValues(\.count))")
        return true
    }

    func seedDefaultDataIfNeeded() async throws {
        guard !userDefaults.initialSetupCompleted else { return }
        let languages = seedLanguages()
        let (categoryCount, accountCount) = try await store.writer.read { db in
            (try CategoryRecord.fetchCount(db), try AccountRecord.fetchCount(db))
        }
        let categorySeeds = try Self.loadSeeds([CategorySeed].self, resource: Constants.categoriesResource)
        // Also when the space already has categories: default ids are the same in every space.
        saveDefaultCategoryOrderIfNeeded(categorySeeds)
        if categoryCount == 0 {
            try await categoryRepository.createCategories(Self.parentsFirst(categorySeeds).map { $0.toCategory(languages: languages) })
            Logger.shared.info("Seeded \(categorySeeds.count) default categories")
        }
        if accountCount == 0 {
            let seeds = try Self.loadSeeds([AccountSeed].self, resource: Constants.accountsResource)
            let currency = userDefaults.defaultCurrencyId
            try await accountRepository.createAccounts(seeds.map { $0.toAccount(languages: languages, currencyCode: currency) })
            Logger.shared.info("Seeded \(seeds.count) default accounts")
        }
        userDefaults.initialSetupCompleted = true
    }

    /// Starts this device's category order, the one Reorder changes, with the order of the bundled list.
    ///
    /// An order that's already saved is kept.
    func saveDefaultCategoryOrderIfNeeded(_ seeds: [CategorySeed]) {
        guard userDefaults.categoryOrder.isEmpty else { return }
        userDefaults.categoryOrder = Dictionary(uniqueKeysWithValues: seeds.enumerated().map { ($1.id, $0) })
    }

    /// Top-level categories before their children, each group in file order.
    static func parentsFirst(_ seeds: [CategorySeed]) -> [CategorySeed] {
        seeds.filter { $0.parentCategoryId == nil } + seeds.filter { $0.parentCategoryId != nil }
    }

    static func loadSeeds<T: Decodable>(_ type: T.Type, resource: String) throws -> T {
        guard let url = Bundle.module.url(forResource: resource, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(type, from: try Data(contentsOf: url))
    }

    func refreshAllRepositories() async {
        await accountRepository.refresh()
        await categoryRepository.refresh()
        await transactionRepository.refresh()
        await favoriteRepository.refresh()
        await budgetLineRepository.refresh()
        await merchantCategoryRepository.refresh()
    }

    /// The languages default names are picked from, most preferred first: the language chosen in
    /// Settings, then the device's. `SeedLanguage` skips the ones the seed files don't cover.
    func seedLanguages() -> [String] {
        let chosen = userDefaults.appUILanguage.flatMap { $0.isEmpty ? nil : $0 }
        return (chosen.map { [$0] } ?? []) + preferredLanguages()
    }

    /// A write can fail because the shared file is gone: check that first, so the recovery screen
    /// appears at once. When the store can't be rebuilt from the document, the reflected heads are
    /// forgotten, so the next open rebuilds it fully instead of keeping rows the file doesn't have.
    func resyncAfterFailedWrite() async {
        if let cloudSharing { await writeGate.recheckOpenSharedFile(cloudSharing) }
        if await !rehydrateFromAutomerge() { cloudSharing?.markReflected(Data()) }
        storeChangesSubject.send(.all)
    }

    func apply(_ changes: DocumentChanges) async -> (wasIncremental: Bool, isUpToDate: Bool) {
        guard case .entities(let entities) = changes else {
            return (false, await rehydrateFromAutomerge())
        }
        guard !entities.isEmpty else { return (true, true) }
        do {
            let applied = try await writeGate.exclusively { try await applyIncrementally(entities) }
            guard applied else {
                Logger.shared.info("[LocalStoreHydration] change needs a full rebuild")
                return (false, await rehydrateFromAutomerge())
            }
        } catch {
            Logger.shared.error("[LocalStoreHydration] incremental update failed, rebuilding: \(error)")
            return (false, await rehydrateFromAutomerge())
        }
        await refreshAllRepositories()
        return (true, true)
    }

    func availabilityDidChange(_ availability: DocumentAvailability) async {
        switch availability {
        case .closed:
            break
        case .opening:
            await writeGate.hold()
        case .available:
            isUnavailableSubject.send(false)
            await hydrateIfNeeded()
        case .unavailable:
            await writeGate.refuse(because: availability)
            // After the gate refuses: work released by this signal must not see held writes.
            isUnavailableSubject.send(true)
        }
    }
}
