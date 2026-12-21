import Analytics
import CoreDomain
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreUtilities
import GRDB
import StorageApi
@testable import SQLiteStore
import TestSupport
import XCTest

/// An incremental update (`applyExternalChanges(.entities)`) must leave the store exactly as a
/// full rebuild from the same document would.
@MainActor
final class IncrementalHydrationTests: XCTestCase {
    private var document: DocumentState!
    private var storage: MockSyncableStorage!
    private let date = Date(timeIntervalSince1970: 1_700_000_000)

    override func setUp() async throws {
        try await super.setUp()
        document = DocumentState()
        storage = MockSyncableStorage()
        storage.fetchAllHandler = { [unowned self] type in document.entities(of: type) }
        // `fetch(id:)` of the mock looks entities up in `fetchAllHandler`'s results.
        document.accounts = [account("cash"), account("card")]
        document.categories = [category("food"), category("lunch", parent: "food"), category("rent")]
        document.budgetLines = [
            .income(amount: 4_000, currencyCode: "USD"),
            .category("food", amount: 500, currencyCode: "USD")
        ]
        document.merchantCategories = [mapping("lidl", merchant: "Lidl", category: "food")]
        document.transactions = [
            transaction("t1", amount: 10, account: "cash", category: "food"),
            transaction("t2", amount: 20, account: "card", category: "lunch", tags: ["work"]),
            transaction("split-a", amount: 12, account: "cash", group: "split"),
            transaction("split-b", amount: 18, account: "cash", group: "split")
        ]
    }

    func testEditTransaction_MatchesFullRebuild() async throws {
        try await assertIncrementalMatchesFull(changes: [.transaction: ["t1"]]) {
            document.update("t1") {
                $0.fromAmount = 99
                $0.fromAccountId = "card"
                $0.tags = ["new-tag"]
            }
        }
    }

    func testAddAndDeleteTransactions_MatchesFullRebuild() async throws {
        try await assertIncrementalMatchesFull(changes: [.transaction: ["t2", "t3"]]) {
            document.transactions.removeAll { $0.id == "t2" }
            document.transactions.append(transaction("t3", amount: 5, account: "card", category: "rent"))
        }
    }

    func testDeleteSplitPart_KeepsTheOtherPart() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(changes: [.transaction: ["split-a"]]) {
            document.transactions.removeAll { $0.id == "split-a" }
        }
        let ids = try transactionIds(in: incremental)
        XCTAssertFalse(ids.contains("split-a"))
        XCTAssertTrue(ids.contains("split-b"))
    }

    func testAddPart_JoinsTheGroup() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(changes: [.transaction: ["split-c"]]) {
            document.transactions.append(transaction("split-c", amount: 1, account: "cash", group: "split"))
        }
        let part = try await incremental.writer.read { db in try TransactionRecord.fetchOne(db, key: "split-c") }
        XCTAssertEqual(part?.toDomain().groupId, "split")
    }

    func testPartLeavesTheGroup_IsAppliedIncrementally() async throws {
        try await assertIncrementalMatchesFull(changes: [.transaction: ["split-a"]]) {
            document.update("split-a") { $0.groupId = nil }
        }
    }

    func testEditPart_MatchesFullRebuild() async throws {
        try await assertIncrementalMatchesFull(changes: [.transaction: ["split-b"]]) {
            document.update("split-b") { $0.notes = "dinner" }
        }
    }

    func testTransactionWithMissingReferences_IsRepaired() async throws {
        try await assertIncrementalMatchesFull(changes: [.transaction: ["t4", "t5"]]) {
            document.transactions.append(transaction("t4", amount: 1, account: "cash", category: "gone"))
            document.transactions.append(transaction("t5", amount: 1, account: "gone"))
        }
    }

    func testEditAccountAndCategory_MatchesFullRebuild() async throws {
        let changes: [DocumentCollection: Set<String>] = [
            .account: ["cash"],
            .spendingCategory: ["lunch"]
        ]
        try await assertIncrementalMatchesFull(changes: changes) {
            document.accounts[0].name = "Wallet"
            document.accounts[0].initialBalance = 500
            document.categories[1].name = "Lunch out"
        }
    }

    func testFullRebuild_KeepsLocalFavorites() async throws {
        let (service, store) = try makeService()
        // A rebuild into a store without favorites seeds them from the transactions (the SwiftData
        // rebuild did not: only hydration of an empty store did), so the local favorite goes in first.
        let local = Favorite(id: "local", accountId: "cash", categoryId: "food", createdAt: date, updatedAt: date)
        try await store.writer.write { db in try FavoriteRecord.from(local).insert(db) }
        await service.applyExternalChanges(.all)

        await service.applyExternalChanges(.all)

        let favorites = try await store.writer.read { db in try FavoriteRecord.fetchAll(db).map { $0.toDomain() } }
        XCTAssertEqual(favorites, [local])
    }

    // MARK: - Tags

    func testTagAddedOnAnotherDevice_ReachesTheTagListWithoutReload() async throws {
        let (service, store) = try makeService()
        await service.applyExternalChanges(.all)
        let tags = TagRepositorySQLiteImpl(store: store, automergeStorage: storage)
        var published: [TagUsage] = []
        let reading = Task { for await usage in tags.tagUsageUpdates() { published = usage } }
        defer { reading.cancel() }
        await waitUntil { published == [TagUsage(name: "work", count: 1)] }

        document.transactions.append(transaction("t3", amount: 5, account: "cash", tags: ["beach"]))
        await service.applyExternalChanges(.entities([.transaction: ["t3"]]))

        await waitUntil { published == [TagUsage(name: "beach", count: 1), TagUsage(name: "work", count: 1)] }
    }

    func testHiddenTransactionsDontCountTags_AndASplitCountsOnce() async throws {
        document.transactions.append(transaction("orphan", amount: 1, account: "gone", tags: ["ghost"]))
        document.update("split-a") { $0.tags = ["shop"] }
        document.update("split-b") { $0.tags = ["shop"] }
        let (service, store) = try makeService()
        await service.applyExternalChanges(.all)

        let usage = try await TagRepositorySQLiteImpl(store: store, automergeStorage: storage).tagUsage()

        XCTAssertEqual(usage, [TagUsage(name: "shop", count: 1), TagUsage(name: "work", count: 1)])
    }

    // MARK: - Budget lines

    func testFullRebuild_ReadsBudgetLines() async throws {
        let (service, store) = try makeService()

        await service.applyExternalChanges(.all)

        let lines = try await store.writer.read { db in try BudgetLineRecord.fetchLines(db) }
        XCTAssertEqual(Set(lines), Set(document.budgetLines))
    }

    func testAddEditAndDeleteBudgetLines_AppliedIncrementally_MatchFullRebuild() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(
            changes: [.budgetLine: [BudgetLine.incomeId, "food", BudgetLine.otherId]]
        ) {
            document.budgetLines = [
                .income(amount: 4_500, currencyCode: "EUR"),
                .other(amount: 200, currencyCode: "USD")
            ]
        }
        let lines = try await incremental.writer.read { db in try BudgetLineRecord.fetchLines(db) }
        XCTAssertEqual(lines.map(\.id), [BudgetLine.incomeId, BudgetLine.otherId])
        XCTAssertEqual(lines.first?.amount, 4_500)
    }

    func testBudgetLineOfADeletedCategory_IsKept() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(
            changes: [.spendingCategory: ["rent"], .budgetLine: ["rent"]],
            expectIncremental: false
        ) {
            document.categories.removeAll { $0.id == "rent" }
            document.budgetLines.append(.category("rent", amount: 900, currencyCode: "USD"))
        }
        let lineIds = try await incremental.writer.read { db in try BudgetLineRecord.fetchLines(db).map(\.id) }
        XCTAssertTrue(lineIds.contains("rent"), "the Budgets feature hides it; the store keeps it")
    }

    // MARK: - Merchant categories

    func testFullRebuild_ReadsMerchantCategories() async throws {
        let (service, store) = try makeService()

        await service.applyExternalChanges(.all)

        let mappings = try await store.writer.read { db in try MerchantCategoryRecord.fetchMappings(db) }
        XCTAssertEqual(mappings, document.merchantCategories)
    }

    func testAddEditAndDeleteMerchantCategories_AppliedIncrementally_MatchFullRebuild() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(
            changes: [.merchantCategory: ["lidl", "benu", "pet-zone"]]
        ) {
            document.merchantCategories = [
                mapping("benu", merchant: "Benu Apoteka", category: "rent"),
                mapping("pet-zone", merchant: "Pet Zone Sm", category: "lunch")
            ]
        }
        let mappings = try await incremental.writer.read { db in try MerchantCategoryRecord.fetchMappings(db) }
        XCTAssertEqual(mappings.map(\.id), ["benu", "pet-zone"], "the deleted mapping is gone, sorted by merchant")
    }

    func testMerchantCategoryEdit_IsAppliedWithoutAFullRebuild() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(changes: [.merchantCategory: ["lidl"]]) {
            document.merchantCategories = [mapping("lidl", merchant: "LIDL", category: "rent")]
        }
        let mappings = try await incremental.writer.read { db in try MerchantCategoryRecord.fetchMappings(db) }
        XCTAssertEqual(mappings.first?.categoryId, "rent")
        XCTAssertEqual(mappings.first?.merchant, "LIDL")
    }

    func testMerchantCategoryOfADeletedCategory_IsKept() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(
            changes: [.spendingCategory: ["food"]],
            expectIncremental: false
        ) {
            document.categories.removeAll { $0.id == "food" }
        }
        let mappings = try await incremental.writer.read { db in try MerchantCategoryRecord.fetchMappings(db) }
        XCTAssertEqual(mappings.map(\.categoryId), ["food"], "it reads as no mapping until the category comes back")
    }

    func testDeleteAccount_FallsBackToFullRebuild() async throws {
        let (incremental, _) = try await assertIncrementalMatchesFull(changes: [.account: ["card"]], expectIncremental: false) {
            document.accounts.removeAll { $0.id == "card" }
        }
        let ids = try transactionIds(in: incremental)
        XCTAssertFalse(ids.contains("t2"), "the deleted account's transactions are hidden")
    }

    func testDeleteCategory_FallsBackToFullRebuild() async throws {
        try await assertIncrementalMatchesFull(changes: [.spendingCategory: ["food"]], expectIncremental: false) {
            document.categories.removeAll { $0.id == "food" }
        }
    }
}

// MARK: - Helpers

private extension IncrementalHydrationTests {
    final class DocumentState {
        var transactions: [Transaction] = []
        var accounts: [Account] = []
        var categories: [SpendingCategory] = []
        var budgetLines: [BudgetLine] = []
        var merchantCategories: [MerchantCategory] = []

        func entities(of type: Any.Type) -> [Any] {
            switch type {
            case is Transaction.Type: transactions
            case is Account.Type: accounts
            case is SpendingCategory.Type: categories
            case is BudgetLine.Type: budgetLines
            case is MerchantCategory.Type: merchantCategories
            default: []
            }
        }

        func update(_ id: String, _ change: (inout Transaction) -> Void) {
            guard let index = transactions.firstIndex(where: { $0.id == id }) else { return }
            change(&transactions[index])
        }
    }

    struct Snapshot: Equatable {
        let transactions: [Transaction]
        /// Read through the repository, so each account carries its computed balance.
        let accounts: [Account]
        let categories: [SpendingCategory]
        /// Tags in use come from the transactions' tag rows, so no stale tag outlives its last user.
        let usedTags: Set<String>
        let budgetLines: [BudgetLine]
        let merchantCategories: [MerchantCategory]
    }

    /// Hydrates one store fully, applies `mutate` to the document and updates that store
    /// incrementally, then compares it with a second store rebuilt fully from the mutated document.
    @discardableResult
    func assertIncrementalMatchesFull(
        changes: [DocumentCollection: Set<String>],
        expectIncremental: Bool = true,
        file: StaticString = #filePath,
        line: UInt = #line,
        mutate: () -> Void
    ) async throws -> (incremental: LocalStore, full: LocalStore) {
        let (incrementalService, incremental) = try makeService()
        await incrementalService.applyExternalChanges(.all)
        mutate()
        let appliedIncrementally = await incrementalService.applyExternalChanges(.entities(changes))
        XCTAssertEqual(appliedIncrementally, expectIncremental, "update path", file: file, line: line)

        let (fullService, full) = try makeService()
        await fullService.applyExternalChanges(.all)

        let incrementalSnapshot = try await snapshot(of: incremental)
        let fullSnapshot = try await snapshot(of: full)
        XCTAssertEqual(incrementalSnapshot, fullSnapshot, file: file, line: line)
        return (incremental, full)
    }

    func makeService() throws -> (LocalStoreHydrationService, LocalStore) {
        let store = try LocalStore.inMemory()
        let service = LocalStoreHydrationService(
            store: store,
            automergeStorage: storage,
            analytics: NoOpAnalyticsService(),
            categoryRepository: MockCategoryRepository(),
            accountRepository: MockAccountRepository(),
            transactionRepository: MockTransactionRepository(),
            favoriteRepository: MockFavoriteRepository(),
            budgetLineRepository: MockBudgetLineRepository(),
            merchantCategoryRepository: MockMerchantCategoryRepository(),
            userDefaults: UserDefaultsStorage(defaults: Foundation.UserDefaults(suiteName: "IncrementalHydrationTests-\(UUID().uuidString)")!)
        )
        return (service, store)
    }

    func snapshot(of store: LocalStore) async throws -> Snapshot {
        let accounts = try await AccountRepositorySQLiteImpl(
            store: store,
            automergeStorage: storage,
            analytics: NoOpAnalyticsService()
        ).getAccounts()
        return try await store.writer.read { db in
            Snapshot(
                transactions: try TransactionRecord.fetchAll(db).map { $0.toDomain() }.sorted { $0.id < $1.id },
                accounts: accounts.sorted { $0.id < $1.id },
                categories: try CategoryRecord.fetchAll(db).map { $0.toDomain() }.sorted { $0.id < $1.id },
                usedTags: Set(try String.fetchAll(db, sql: "SELECT tag FROM transaction_tag")),
                budgetLines: try BudgetLineRecord.fetchLines(db),
                merchantCategories: try MerchantCategoryRecord.fetchMappings(db)
            )
        }
    }

    func transactionIds(in store: LocalStore) throws -> [String] {
        try store.writer.read { db in try TransactionRecord.fetchAll(db).map(\.id) }
    }

    func account(_ id: String) -> Account {
        Account(id: id, name: id, type: .cash, currencyCode: "USD", initialBalance: 100, createdAt: date, updatedAt: date)
    }

    func mapping(
        _ id: String,
        merchant: String,
        category: String
    ) -> MerchantCategory {
        MerchantCategory(id: id, merchant: merchant, categoryId: category)
    }

    func category(_ id: String, parent: String? = nil) -> SpendingCategory {
        SpendingCategory(id: id, name: id, parentCategoryId: parent)
    }

    func transaction(
        _ id: String,
        amount: Amount,
        account: String,
        category: String? = nil,
        group: String? = nil,
        tags: [String] = []
    ) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: amount,
            fromAccountId: account,
            categoryId: category,
            description: "Shop \(id)",
            date: date,
            tags: tags,
            groupId: group,
            createdAt: date,
            updatedAt: date
        )
    }
}
