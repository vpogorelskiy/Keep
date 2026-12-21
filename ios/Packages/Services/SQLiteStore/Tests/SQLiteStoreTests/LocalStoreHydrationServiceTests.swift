import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import CoreUtilities
import GRDB
import StorageApi
@testable import SQLiteStore
import TestSupport
import XCTest

@MainActor
final class LocalStoreHydrationServiceTests: XCTestCase {
    private var store: LocalStore!
    private var mockAutomerge: MockSyncableStorage!
    private var mockSharing: MockCloudSharing!
    private var categoryRepository: MockCategoryRepository!
    private var userDefaults: UserDefaultsStorage!
    private var sut: LocalStoreHydrationService!

    override func setUp() async throws {
        try await try await super.setUp()
        store = try LocalStore.inMemory()
        mockAutomerge = MockSyncableStorage()
        mockSharing = MockCloudSharing()
        categoryRepository = MockCategoryRepository()
        userDefaults = UserDefaultsStorage(defaults: Foundation.UserDefaults(suiteName: "HydrationTests-\(UUID().uuidString)")!)
        sut = makeService(categoryRepository: categoryRepository)
    }

    override func tearDown() async throws {
        sut = nil
        userDefaults = nil
        categoryRepository = nil
        mockSharing = nil
        mockAutomerge = nil
        store = nil
        try await super.tearDown()
    }

    // MARK: - External changes

    func testExternalChangesPublisher_RehydratesTheStore() async throws {
        let tx = Transaction(
            id: "tx-1",
            type: .expense,
            fromAmount: 10,
            toAmount: 0,
            fromAccountId: "acc-1",
            toAccountId: "",
            date: Date(timeIntervalSince1970: 1_700_000_000),
            tags: []
        )
        let acc = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", initialBalance: 0)
        setDocument(transactions: [tx], accounts: [acc])

        await sut.start()
        mockSharing.sendExternalChange()

        // Wait for the async Task launched from the Combine sink.
        await waitUntil { (try? self.count(TransactionRecord.self)) == 1 }
        XCTAssertEqual(try count(TransactionRecord.self), 1)
        XCTAssertEqual(try count(AccountRecord.self), 1)
    }

    // MARK: - Rebuild

    func testRehydrate_StoresSplitPartsWithTheirGroupId() async throws {
        let partA = Transaction(id: "part-a", type: .expense, fromAmount: 10, fromAccountId: "acc-1", groupId: "group")
        let partB = Transaction(id: "part-b", type: .expense, fromAmount: 20, fromAccountId: "acc-1", groupId: "group")
        let account = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", initialBalance: 0)
        setDocument(transactions: [partB, partA], accounts: [account])

        await sut.rehydrateFromAutomerge()

        let stored = try await store.writer.read { db in try TransactionRecord.fetchAll(db).map { $0.toDomain() } }
        let byId = Dictionary(uniqueKeysWithValues: stored.map { ($0.id, $0.groupId) })
        XCTAssertEqual(byId, ["part-a": "group", "part-b": "group"])
    }

    func testRehydrate_WhenTheDocumentCantBeRead_KeepsCurrentData() async throws {
        try insert(Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD"))
        mockAutomerge.shouldThrowOnFetchAll = NSError(domain: "test", code: 1)

        let succeeded = await sut.rehydrateFromAutomerge()

        XCTAssertFalse(succeeded)
        XCTAssertEqual(try count(AccountRecord.self), 1)
    }

    func testRehydrate_WhenInsertingFailsMidway_KeepsThePreviousDataInOneTransaction() async throws {
        let existing = Account(id: "old", name: "Old", type: .cash, currencyCode: "USD", initialBalance: 5)
        try insert(existing)
        try await store.writer.write { db in
            try CategoryRecord.from(SpendingCategory(id: "old-category", name: "Old")).insert(db)
            try TransactionRecord.write(Transaction(id: "old-tx", type: .expense, fromAmount: 1, fromAccountId: "old"), in: db)
        }
        // The same account id twice: the second insert violates the primary key after the tables
        // were cleared and other rows written.
        let duplicate = Account(id: "dup", name: "Dup", type: .cash, currencyCode: "USD")
        setDocument(
            transactions: [Transaction(id: "new-tx", type: .expense, fromAmount: 1, fromAccountId: "dup")],
            accounts: [duplicate, duplicate],
            categories: [SpendingCategory(id: "new-category", name: "New")]
        )

        let succeeded = await sut.rehydrateFromAutomerge()

        XCTAssertFalse(succeeded)
        let (accounts, categories, transactions) = try await store.writer.read { db in
            (
                try AccountRecord.fetchAll(db).map(\.id),
                try CategoryRecord.fetchAll(db).map(\.id),
                try TransactionRecord.fetchAll(db).map(\.id)
            )
        }
        XCTAssertEqual(accounts, ["old"])
        XCTAssertEqual(categories, ["old-category"])
        XCTAssertEqual(transactions, ["old-tx"])
    }

    func testRehydrate_ReplacesSyncedRows_KeepsFavoritesDraftsAndLocalTags() async throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try insert(Account(id: "old", name: "Old", type: .cash, currencyCode: "USD", createdAt: date, updatedAt: date))
        let local = Favorite(id: "local", accountId: "old", description: "Mine", createdAt: date, updatedAt: date)
        let draft = TransactionDraft(
            transaction: Transaction(id: "d1", type: .expense, fromAmount: 5, fromAccountId: "old", date: date, isDraft: true, createdAt: date, updatedAt: date),
            spokenText: "coffee",
            pendingInterpretation: nil,
            createdAt: date
        )
        try await store.writer.write { db in
            try TransactionRecord.write(Transaction(id: "old-tx", type: .expense, fromAmount: 1, fromAccountId: "old", tags: ["stale"]), in: db)
            try FavoriteRecord.from(local).insert(db)
            try DraftRecord.from(draft).insert(db)
            try TagRecord(name: "kids", createdAt: 1_000).insert(db)
        }
        let account = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", createdAt: date, updatedAt: date)
        let described = Transaction(id: "t-1", type: .expense, fromAmount: 3, fromAccountId: "acc-1", description: "Coffee", date: date, tags: ["trip"], createdAt: date, updatedAt: date)
        setDocument(transactions: [described], accounts: [account])

        let succeeded = await sut.rehydrateFromAutomerge()

        XCTAssertTrue(succeeded)
        let state = try await store.writer.read { db in
            (
                accounts: try AccountRecord.fetchAll(db).map(\.id),
                transactions: try TransactionRecord.fetchAll(db).map(\.id),
                favorites: try FavoriteRecord.fetchAll(db).map(\.id),
                drafts: try DraftRecord.fetchAll(db).map(\.id),
                localTags: try TagRecord.fetchAll(db).map(\.name),
                usedTags: try String.fetchAll(db, sql: "SELECT DISTINCT tag FROM transaction_tag")
            )
        }
        XCTAssertEqual(state.accounts, ["acc-1"])
        XCTAssertEqual(state.transactions, ["t-1"])
        XCTAssertEqual(state.favorites, ["local"])
        XCTAssertEqual(state.drafts, ["d1"])
        XCTAssertEqual(state.localTags, ["kids"])
        XCTAssertEqual(state.usedTags, ["trip"], "the replaced transaction's tag is gone with it")
    }

    func testRehydrate_ReplacesBudgetLines_AndRefreshesTheirRepository() async throws {
        let budgetLines = MockBudgetLineRepository()
        sut = makeService(categoryRepository: categoryRepository, budgetLineRepository: budgetLines)
        try await store.writer.write { db in
            try BudgetLineRecord.from(.category("gone", amount: 100, currencyCode: "USD")).insert(db)
        }
        let lines: [BudgetLine] = [
            .income(amount: 4_000, currencyCode: "USD"),
            .category("missing-category", amount: 300, currencyCode: "EUR")
        ]
        setDocument(budgetLines: lines)

        let succeeded = await sut.rehydrateFromAutomerge()

        XCTAssertTrue(succeeded)
        let stored = try await store.writer.read { db in try BudgetLineRecord.fetchLines(db) }
        XCTAssertEqual(Set(stored), Set(lines), "a line whose category is missing is kept")
        XCTAssertEqual(budgetLines.refreshCount, 1)
    }

    func testRehydrate_ReplacesMerchantCategories_AndRefreshesTheirRepository() async throws {
        let repository = MockMerchantCategoryRepository()
        sut = makeService(categoryRepository: categoryRepository, merchantCategoryRepository: repository)
        try await store.writer.write { db in
            try MerchantCategoryRecord.from(Self.mapping("Gone", categoryId: "food")).insert(db)
        }
        let mappings = [Self.mapping("Lidl", categoryId: "groceries"), Self.mapping("Pet Zone Sm", categoryId: "missing-category")]
        setDocument(merchantCategories: mappings)

        let succeeded = await sut.rehydrateFromAutomerge()

        XCTAssertTrue(succeeded)
        let stored = try await store.writer.read { db in try MerchantCategoryRecord.fetchMappings(db) }
        XCTAssertEqual(stored, mappings, "a mapping whose category is missing is kept")
        XCTAssertEqual(repository.refreshCount, 1)
    }

    func testHydrateIfNeeded_StoreWithOnlyMerchantCategories_CountsAsEmpty() async throws {
        try await store.writer.write { db in
            try MerchantCategoryRecord.from(Self.mapping("Lidl", categoryId: "groceries")).insert(db)
        }
        let account = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD")
        let mapping = Self.mapping("Benu Apoteka", categoryId: "pharmacy")
        setDocument(accounts: [account], merchantCategories: [mapping])

        await sut.hydrateIfNeeded()

        let state = try await store.writer.read { db in
            (accounts: try AccountRecord.fetchAll(db).map(\.id), mappings: try MerchantCategoryRecord.fetchMappings(db))
        }
        XCTAssertEqual(state.accounts, ["acc-1"], "the store was filled from the document")
        XCTAssertEqual(state.mappings, [mapping])
    }

    func testHydrateIfNeeded_StoreWithOnlyBudgetLines_CountsAsEmpty() async throws {
        try await store.writer.write { db in
            try BudgetLineRecord.from(.income(amount: 4_000, currencyCode: "USD")).insert(db)
        }
        let account = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD")
        let line = BudgetLine.other(amount: 500, currencyCode: "USD")
        setDocument(accounts: [account], budgetLines: [line])

        await sut.hydrateIfNeeded()

        let state = try await store.writer.read { db in
            (accounts: try AccountRecord.fetchAll(db).map(\.id), lines: try BudgetLineRecord.fetchLines(db))
        }
        XCTAssertEqual(state.accounts, ["acc-1"], "the store was filled from the document")
        XCTAssertEqual(state.lines, [line])
    }

    func testRehydrate_DoesNotBringBackFavoritesTheUserDeleted() async throws {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let account = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD", createdAt: date, updatedAt: date)
        let described = Transaction(id: "t-1", type: .expense, fromAmount: 3, fromAccountId: "acc-1", description: "Coffee", date: date, createdAt: date, updatedAt: date)
        try insert(account)
        setDocument(transactions: [described], accounts: [account])

        let succeeded = await sut.rehydrateFromAutomerge()

        XCTAssertTrue(succeeded)
        let favorites = try await store.writer.read { db in try FavoriteRecord.fetchCount(db) }
        XCTAssertEqual(favorites, 0, "only the first fill of an empty store seeds favorites")
    }

    func testRehydrate_KeepsLocalFavoritesAndDoesNotSeed() async throws {
        let local = Favorite(id: "local", accountId: "acc-1", description: "Mine")
        try await store.writer.write { db in try FavoriteRecord.from(local).insert(db) }
        let described = Transaction(id: "t-1", type: .expense, fromAmount: 3, fromAccountId: "acc-1", description: "Coffee")
        let account = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD")
        setDocument(transactions: [described], accounts: [account])

        await sut.rehydrateFromAutomerge()

        let ids = try await store.writer.read { db in try FavoriteRecord.fetchAll(db).map(\.id) }
        XCTAssertEqual(ids, ["local"])
    }

    // MARK: - Seeding

    func testSeedDefaultData_RestoresDeletedDefaultsOnly() async throws {
        try await sut.seedDefaultData()

        let restored = mockAutomerge.restoredIds
        XCTAssertEqual(Set(restored.keys), ["SpendingCategory", "Account"])
        XCTAssertFalse(restored["SpendingCategory"]?.isEmpty ?? true)
        XCTAssertFalse(restored["Account"]?.isEmpty ?? true)
    }

    func testSeedDefaultData_WhenTheDocumentCantBeRead_ThrowsAndRestoresNothing() async throws {
        mockAutomerge.shouldThrowOnFetchAll = NSError(domain: "document", code: 1)

        do {
            try await sut.seedDefaultData()
            XCTFail("expected the read error to reach the caller")
        } catch {}

        XCTAssertTrue(mockAutomerge.restoredIds.isEmpty, "no default may be restored over data that wasn't read")
        XCTAssertTrue(categoryRepository.createdCategories.isEmpty)
    }

    func testSeedDefaultData_AddsSubscriptionsKidsPetsAndDebt() async throws {
        try await sut.seedDefaultData()

        let byId = Dictionary(uniqueKeysWithValues: categoryRepository.createdCategories.map { ($0.id, $0) })
        for (parentId, childIds) in Self.newDefaultGroups {
            XCTAssertNil(byId[parentId]?.parentCategoryId, parentId)
            for childId in childIds {
                XCTAssertEqual(byId[childId]?.parentCategoryId, parentId, childId)
            }
        }
    }

    func testSeedDefaultData_KeepsAnExistingCategoryWhereTheUserHasIt() async throws {
        let existingStreaming = SpendingCategory(id: "streaming", name: "Streaming", parentCategoryId: "entertainment")
        mockAutomerge.fetchAllHandler = { type in
            type is SpendingCategory.Type ? [existingStreaming] : []
        }

        try await sut.seedDefaultData()

        let createdIds = Set(categoryRepository.createdCategories.map(\.id))
        XCTAssertFalse(createdIds.contains("streaming"))
        XCTAssertTrue(createdIds.contains("subscriptions"))
    }

    func testHydrateIfNeeded_OnFirstLaunch_SeedsTheBundledDefaultCategoriesAndAccounts() async throws {
        userDefaults.appUILanguage = "en"
        userDefaults.defaultCurrencyId = "EUR"
        let repositories = makeRealRepositories()
        let service = makeService(
            categoryRepository: repositories.categories,
            accountRepository: repositories.accounts
        )

        await service.hydrateIfNeeded()

        let categorySeeds = try Self.defaultSeedEntries(resource: "DefaultCategories")
        let accountSeeds = try Self.defaultSeedEntries(resource: "DefaultAccounts")
        let categories = try await repositories.categories.getCategories()
        let accounts = try await repositories.accounts.getAccounts()
        XCTAssertEqual(Set(categories.map(\.id)), Set(categorySeeds.compactMap { $0["id"] as? String }))
        XCTAssertEqual(Set(accounts.map(\.id)), Set(accountSeeds.compactMap { $0["id"] as? String }))
        XCTAssertFalse(categories.isEmpty)
        XCTAssertFalse(accounts.isEmpty)
        XCTAssertTrue(accounts.allSatisfy { $0.currencyCode == "EUR" })
        for seed in categorySeeds {
            let id = seed["id"] as? String ?? "?"
            let names = seed["name"] as? [String: String] ?? [:]
            let category = categories.first { $0.id == id }
            XCTAssertEqual(category?.name, names["en"], id)
            XCTAssertEqual(category?.parentCategoryId, seed["parentCategoryId"] as? String, id)
        }
        XCTAssertTrue(userDefaults.initialSetupCompleted)
    }

    func testHydrateIfNeeded_InAnUncoveredLanguage_SeedsEnglishNames() async throws {
        let repositories = makeRealRepositories()
        let service = makeService(
            categoryRepository: repositories.categories,
            accountRepository: repositories.accounts,
            preferredLanguages: ["ja-JP"]
        )

        await service.hydrateIfNeeded()

        let categories = try await repositories.categories.getCategories()
        let accounts = try await repositories.accounts.getAccounts()
        XCTAssertEqual(categories.first { $0.id == "groceries" }?.name, "Groceries")
        XCTAssertEqual(accounts.first { $0.id == "default-cash" }?.name, "Cash")
    }

    func testHydrateIfNeeded_SeedsInTheFirstCoveredDeviceLanguage() async throws {
        let repositories = makeRealRepositories()
        let service = makeService(
            categoryRepository: repositories.categories,
            accountRepository: repositories.accounts,
            preferredLanguages: ["ja-JP", "pt-BR"]
        )

        await service.hydrateIfNeeded()

        let categories = try await repositories.categories.getCategories()
        let accounts = try await repositories.accounts.getAccounts()
        XCTAssertEqual(categories.first { $0.id == "housing" }?.name, "Moradia")
        XCTAssertEqual(accounts.first { $0.id == "default-savings" }?.name, "Poupança")
    }

    func testHydrateIfNeeded_TheLanguageChosenInSettingsWinsOverTheDevice() async throws {
        userDefaults.appUILanguage = "de-DE"
        let repositories = makeRealRepositories()
        let service = makeService(
            categoryRepository: repositories.categories,
            accountRepository: repositories.accounts,
            preferredLanguages: ["fr-FR"]
        )

        await service.hydrateIfNeeded()

        let accounts = try await repositories.accounts.getAccounts()
        XCTAssertEqual(accounts.first { $0.id == "default-cash" }?.name, "Bargeld")
    }

    /// The device's currency is the default currency by then (`SetupDefaultCurrencyIfNeededUseCase` runs first).
    func testHydrateIfNeeded_WithoutADefaultCurrency_SeedsAccountsInUSD() async throws {
        let repositories = makeRealRepositories()
        let service = makeService(
            categoryRepository: repositories.categories,
            accountRepository: repositories.accounts
        )

        await service.hydrateIfNeeded()

        let accounts = try await repositories.accounts.getAccounts()
        XCTAssertFalse(accounts.isEmpty)
        XCTAssertTrue(accounts.allSatisfy { $0.currencyCode == "USD" })
    }

    func testHydrateIfNeeded_AfterTheInitialSetup_DoesNotSeedAgain() async throws {
        userDefaults.initialSetupCompleted = true
        let repositories = makeRealRepositories()
        let service = makeService(
            categoryRepository: repositories.categories,
            accountRepository: repositories.accounts
        )

        await service.hydrateIfNeeded()

        XCTAssertEqual(try count(CategoryRecord.self), 0)
        XCTAssertEqual(try count(AccountRecord.self), 0)
    }

    func testDefaultCategories_HaveAllSeedLanguagesAndBareIconIds() throws {
        let entries = try Self.defaultSeedEntries(resource: "DefaultCategories")
            + Self.defaultSeedEntries(resource: "DefaultAccounts")

        for entry in entries {
            let id = entry["id"] as? String ?? "?"
            let names = entry["name"] as? [String: String] ?? [:]
            XCTAssertEqual(Set(names.keys), Self.seedLanguages, id)
            XCTAssertTrue(names.values.allSatisfy { !$0.isEmpty }, id)
            let icon = entry["icon"] as? String ?? ""
            XCTAssertFalse(icon.isEmpty || icon.hasPrefix("colorful-"), id)
        }
    }

    // MARK: - Default order

    func testDefaultCategories_AreInTheApprovedPopularityOrder() throws {
        let entries = try Self.defaultSeedEntries(resource: "DefaultCategories")
        let ids = entries.compactMap { $0["id"] as? String }
        // JSON null reads as NSNull, so a missing String means a top-level category.
        let parents = Dictionary(uniqueKeysWithValues: entries.compactMap { entry -> (String, String)? in
            guard let id = entry["id"] as? String, let parent = entry["parentCategoryId"] as? String else { return nil }
            return (id, parent)
        })
        let types = Dictionary(uniqueKeysWithValues: entries.compactMap { entry -> (String, String)? in
            guard let id = entry["id"] as? String, let type = entry["type"] as? String else { return nil }
            return (id, type)
        })
        let topLevel = ids.filter { parents[$0] == nil }

        XCTAssertEqual(topLevel.filter { types[$0] == "income" }, Self.expectedIncomeOrder)
        XCTAssertEqual(topLevel.filter { types[$0] == "expense" }, Self.expectedExpenseOrder)
        for (parent, children) in Self.expectedChildrenOrder {
            XCTAssertEqual(ids.filter { parents[$0] == parent }, children, parent)
        }
    }

    func testHydrateIfNeeded_SeedsCategoriesInTheDefaultOrder() async throws {
        let repositories = makeRealRepositories()
        let service = makeService(
            categoryRepository: repositories.categories,
            accountRepository: repositories.accounts
        )

        await service.hydrateIfNeeded()

        let seedIds = try Self.defaultSeedEntries(resource: "DefaultCategories").compactMap { entry -> (String, Bool)? in
            guard let id = entry["id"] as? String else { return nil }
            return (id, entry["parentCategoryId"] as? String == nil)
        }
        let expected = seedIds.filter(\.1).map(\.0) + seedIds.filter { !$0.1 }.map(\.0)
        let stored = try await repositories.categories.getCategories().map(\.id)
        XCTAssertEqual(stored, expected)
    }

    func testHydrateIfNeeded_OnFirstLaunch_SavesTheDefaultCategoryOrder() async throws {
        await sut.hydrateIfNeeded()

        XCTAssertEqual(userDefaults.categoryOrder, try Self.defaultCategoryPositions())
    }

    /// The first space opened on a new install may already have categories.
    func testHydrateIfNeeded_OnFirstLaunchWithCategories_StillSavesTheDefaultCategoryOrder() async throws {
        try await store.writer.write { db in
            try CategoryRecord.from(SpendingCategory(id: "food", name: "Food")).insert(db)
        }

        await sut.hydrateIfNeeded()

        XCTAssertTrue(categoryRepository.createdCategories.isEmpty)
        XCTAssertEqual(userDefaults.categoryOrder, try Self.defaultCategoryPositions())
    }

    func testHydrateIfNeeded_KeepsASavedCategoryOrder() async {
        userDefaults.categoryOrder = ["housing": 0, "food": 1]

        await sut.hydrateIfNeeded()

        XCTAssertEqual(userDefaults.categoryOrder, ["housing": 0, "food": 1])
    }

    func testSeedDefaultData_SavesTheDefaultCategoryOrderOnlyWhenNoneIsSaved() async throws {
        try await sut.seedDefaultData()
        XCTAssertEqual(userDefaults.categoryOrder, try Self.defaultCategoryPositions())

        userDefaults.categoryOrder = ["housing": 0, "food": 1]
        try await sut.seedDefaultData()
        XCTAssertEqual(userDefaults.categoryOrder, ["housing": 0, "food": 1])
    }

    func testDefaultAccounts_UseCurrentAccountTypes() throws {
        let entries = try Self.defaultSeedEntries(resource: "DefaultAccounts")
        let currentTypes = Set(AccountType.allCases.map(\.rawValue))
        var typesById: [String: String] = [:]

        for entry in entries {
            let id = entry["id"] as? String ?? "?"
            let type = entry["type"] as? String ?? ""
            // A typo would silently read as Other, so check the raw values themselves.
            XCTAssertTrue(currentTypes.contains(type), "\(id) has type \(type)")
            typesById[id] = type
        }
        XCTAssertEqual(typesById["default-savings"], AccountType.savings.rawValue)
        XCTAssertEqual(typesById["default-debit-card"], AccountType.bankAccount.rawValue)
    }

    // MARK: - hydrateIfNeeded

    func testHydrateIfNeeded_AppliesWhatChangedWhileTheAppWasClosed() async throws {
        try insert(Account(id: "known", name: "Old name", type: .cash, currencyCode: "EUR"))
        mockAutomerge.fetchAllHandler = { type in
            type is Account.Type ? [Account(id: "known", name: "New name", type: .cash, currencyCode: "EUR")] : []
        }
        mockSharing.documentVersion = Data([1])
        mockSharing.changesSinceReflected = .entities([.account: ["known"]])

        await sut.hydrateIfNeeded()

        let name = try await store.writer.read { db in try AccountRecord.fetchAll(db).first?.name }
        XCTAssertEqual(name, "New name")
        XCTAssertEqual(mockSharing.reflectedVersions, [Data([1])])
    }

    func testHydrateIfNeeded_RebuildFailure_DoesNotRecordTheVersion() async throws {
        try insert(Account(id: "known", name: "Name", type: .cash, currencyCode: "EUR"))
        mockAutomerge.shouldThrowOnFetchAll = NSError(domain: "document", code: 1)
        mockSharing.documentVersion = Data([1])
        mockSharing.changesSinceReflected = .all

        await sut.hydrateIfNeeded()

        XCTAssertEqual(mockSharing.reflectedVersions, [])
    }

    func testHydrateIfNeeded_EmptyStoreRebuildFailure_ForgetsTheReflectedHeads() async throws {
        mockAutomerge.shouldThrowOnFetchAll = NSError(domain: "document", code: 1)
        mockSharing.documentVersion = Data([1])

        await sut.hydrateIfNeeded()

        XCTAssertEqual(mockSharing.reflectedVersions, [Data()], "a later launch must rebuild fully, not apply changes")
    }

    func testHydrateIfNeeded_DoesNotOverwriteWhenNotEmpty() async throws {
        try insert(Account(id: "acc-existing", name: "Existing", type: .cash, currencyCode: "USD", initialBalance: 0))
        let incoming = Account(id: "acc-incoming", name: "Incoming", type: .cash, currencyCode: "USD", initialBalance: 0)
        mockAutomerge.fetchAllHandler = { type in
            type is Account.Type ? [incoming] : []
        }

        await sut.hydrateIfNeeded()

        let accountIds = try await store.writer.read { db in try AccountRecord.fetchAll(db).map(\.id) }
        XCTAssertTrue(accountIds.contains("acc-existing"))
        XCTAssertFalse(accountIds.contains("acc-incoming"), "hydration must not run when the store has data")
    }

    func testHydrateIfNeeded_WhenEmpty_SeedsFavoritesFromDescribedTransactions() async throws {
        let account = Account(id: "acc-1", name: "Cash", type: .cash, currencyCode: "USD")
        let older = Transaction(id: "t-old", type: .expense, fromAmount: 3, fromAccountId: "acc-1", description: "Coffee", date: Date(timeIntervalSince1970: 100))
        let newer = Transaction(id: "t-new", type: .expense, fromAmount: 5, fromAccountId: "acc-1", description: " coffee ", date: Date(timeIntervalSince1970: 200))
        let lunch = Transaction(id: "t-lunch", type: .expense, fromAmount: 12, fromAccountId: "acc-1", description: "Lunch", date: Date(timeIntervalSince1970: 150))
        let undescribed = Transaction(id: "t-none", type: .expense, fromAmount: 1, fromAccountId: "acc-1")
        setDocument(transactions: [newer, undescribed, lunch, older], accounts: [account])

        await sut.hydrateIfNeeded()

        let favorites = try await store.writer.read { db in
            try FavoriteRecord.fetchAll(db).map { $0.toDomain() }.sorted { $0.order < $1.order }
        }
        XCTAssertEqual(favorites.map(\.description), ["coffee", "Lunch"])
        XCTAssertEqual(favorites.map(\.amount), [5, 12])
        XCTAssertEqual(favorites.map(\.order), [0, 1])
    }
}

// MARK: - Private Methods

private extension LocalStoreHydrationServiceTests {
    func setDocument(
        transactions: [Transaction] = [],
        accounts: [Account] = [],
        categories: [SpendingCategory] = [],
        budgetLines: [BudgetLine] = [],
        merchantCategories: [MerchantCategory] = []
    ) {
        mockAutomerge.fetchAllHandler = { type in
            switch type {
            case is Transaction.Type: return transactions
            case is Account.Type: return accounts
            case is SpendingCategory.Type: return categories
            case is BudgetLine.Type: return budgetLines
            case is MerchantCategory.Type: return merchantCategories
            default: return []
            }
        }
    }

    nonisolated static func mapping(
        _ merchant: String,
        categoryId: String
    ) -> MerchantCategory {
        MerchantCategory(id: "id-\(merchant)", merchant: merchant, categoryId: categoryId)
    }

    func insert(_ account: Account) throws {
        try store.writer.write { db in try AccountRecord.from(account).insert(db) }
    }

    func count<Record: FetchableRecord & TableRecord>(_ type: Record.Type) throws -> Int {
        try store.writer.read { db in try type.fetchCount(db) }
    }

    func makeService(
        categoryRepository: CategoryRepository,
        accountRepository: AccountRepository = MockAccountRepository(),
        budgetLineRepository: BudgetLineRepository = MockBudgetLineRepository(),
        merchantCategoryRepository: MerchantCategoryRepository = MockMerchantCategoryRepository(),
        preferredLanguages: [String] = ["en-US"]
    ) -> LocalStoreHydrationService {
        LocalStoreHydrationService(
            store: store,
            automergeStorage: mockAutomerge,
            cloudSharing: mockSharing,
            analytics: NoOpAnalyticsService(),
            categoryRepository: categoryRepository,
            accountRepository: accountRepository,
            transactionRepository: MockTransactionRepository(),
            favoriteRepository: MockFavoriteRepository(),
            budgetLineRepository: budgetLineRepository,
            merchantCategoryRepository: merchantCategoryRepository,
            userDefaults: userDefaults,
            preferredLanguages: { preferredLanguages }
        )
    }

    func makeRealRepositories() -> (categories: CategoryRepositorySQLiteImpl, accounts: AccountRepositorySQLiteImpl) {
        (
            CategoryRepositorySQLiteImpl(store: store, automergeStorage: MockSyncableStorage(), analytics: NoOpAnalyticsService()),
            AccountRepositorySQLiteImpl(store: store, automergeStorage: MockSyncableStorage(), analytics: NoOpAnalyticsService())
        )
    }

    static let newDefaultGroups: [String: [String]] = [
        "subscriptions": ["streaming", "apps_software", "memberships"],
        "kids": ["childcare", "kids_school", "kids_toys_clothes", "pocket_money"],
        "pets": ["pet_supplies", "vet"],
        "debt": ["loan_payments", "card_payments"]
    ]

    static let expectedIncomeOrder = [
        "salary", "freelance", "investments_income", "gifts_income", "rental", "other_income"
    ]

    static let expectedExpenseOrder = [
        "food", "shopping", "transport", "housing", "subscriptions", "health", "entertainment",
        "kids", "pets", "travel", "debt", "other_expense"
    ]

    static let expectedChildrenOrder: [String: [String]] = [
        "food": ["groceries", "restaurants", "takeaway"],
        "transport": ["fuel", "public_transport", "ride_hailing", "parking", "car_maintenance"],
        "shopping": ["clothing", "home_furniture", "electronics", "gifts_charity"],
        "housing": ["rent_mortgage", "utilities", "internet_phone", "home_maintenance"],
        "subscriptions": ["streaming", "apps_software", "memberships"],
        "health": ["pharmacy", "personal_care", "doctor", "fitness"],
        "entertainment": ["hobbies", "events", "books_education"],
        "kids": ["childcare", "kids_school", "kids_toys_clothes", "pocket_money"],
        "pets": ["pet_supplies", "vet"],
        "travel": ["accommodation", "flights", "travel_activities"],
        "debt": ["card_payments", "loan_payments"],
        "other_expense": ["insurance", "taxes_fees", "savings_investments"]
    ]

    static let seedLanguages: Set<String> = [
        "en", "de", "es", "fr", "it", "pt", "pt-BR", "nl", "sv", "nb", "da", "fi", "pl", "cs", "sk", "uk", "ru", "ro", "hu", "sr-Latn"
    ]

    static func defaultCategoryPositions() throws -> [String: Int] {
        let ids = try defaultSeedEntries(resource: "DefaultCategories").compactMap { $0["id"] as? String }
        return Dictionary(uniqueKeysWithValues: ids.enumerated().map { ($1, $0) })
    }

    /// SPM copies `SQLiteStore_SQLiteStore.bundle` next to the test bundle.
    static func defaultSeedEntries(resource: String) throws -> [[String: Any]] {
        let testBundle = Bundle(for: LocalStoreHydrationServiceTests.self)
        let bundleURL = try XCTUnwrap(
            testBundle.url(forResource: "SQLiteStore_SQLiteStore", withExtension: "bundle")
        )
        let url = try XCTUnwrap(Bundle(url: bundleURL)?.url(forResource: resource, withExtension: "json"))
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
        return try XCTUnwrap(json as? [[String: Any]])
    }
}
