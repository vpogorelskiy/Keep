#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import Foundation
import StorageApi

final class MockCloudSharing: CloudSharingConfigurable {
    var sharingFileURL: URL? = nil
    var hasSharedFileLink = false

    func configureSharedFile(folderURL: URL, fileName: String) async throws {}
    func configureSharedFile(destinationURL: URL) async throws {}
    func openExistingSharedFile(url: URL) async throws {}
    private(set) var moveToLocalCount = 0
    func moveSharedDocumentToLocal() async throws { moveToLocalCount += 1 }
    func openCopyLocally(from url: URL) async throws {}
    func disableSharing() async throws {}
    func resetToNewDocument() async throws {}
    func writeTemporaryDocumentCopy() throws -> URL { URL(fileURLWithPath: "/tmp/test") }
    func writeNewDocument(name: String) throws -> URL { URL(fileURLWithPath: "/tmp/\(name)") }

    var externalChangesPublisher: AnyPublisher<DocumentChanges, Never> { externalSubject.eraseToAnyPublisher() }
    let availabilitySubject = CurrentValueSubject<DocumentAvailability, Never>(.closed)
    var documentAvailability: DocumentAvailability { availabilitySubject.value }
    var documentAvailabilityPublisher: AnyPublisher<DocumentAvailability, Never> { availabilitySubject.eraseToAnyPublisher() }
    func cancelOpening() {}
    var onRecheck: (() -> Void)?
    private(set) var recheckCount = 0
    func recheckOpenSharedFile() async {
        recheckCount += 1
        onRecheck?()
    }

    var documentVersion: Data?
    var changesSinceReflected: DocumentChanges = .entities([:])
    private(set) var reflectedVersions: [Data] = []
    func changesSinceLastReflected() -> DocumentChanges { changesSinceReflected }
    func markReflected(_ version: Data) { reflectedVersions.append(version) }

    func sendExternalChange(_ changes: DocumentChanges = .all) {
        externalSubject.send(changes)
    }

    private let externalSubject = PassthroughSubject<DocumentChanges, Never>()
}

final class MockCategoryRepository: CategoryRepository {
    private(set) var createdCategories: [SpendingCategory] = []

    var categoriesPublisher: AnyPublisher<[SpendingCategory], Never> {
        PassthroughSubject().eraseToAnyPublisher()
    }
    func getCategories() async throws -> [SpendingCategory] { [] }
    func getTopLevelCategories() async throws -> [SpendingCategory] { [] }
    func getSubcategories(parentId: String) async throws -> [SpendingCategory] { [] }
    func getCategory(id: String) async throws -> SpendingCategory? { nil }
    func createCategory(_ category: SpendingCategory) async throws {}
    func createCategories(_ categories: [SpendingCategory]) async throws {
        createdCategories.append(contentsOf: categories)
    }

    func restoreCategories(_ categories: [SpendingCategory]) async throws {}

    func updateCategory(_ category: SpendingCategory) async throws {}
    func deleteCategory(id: String) async throws {}
}

final class MockAccountRepository: AccountRepository {
    var accountsPublisher: AnyPublisher<[Account], Never> {
        PassthroughSubject().eraseToAnyPublisher()
    }
    func getAccounts() async throws -> [Account] { [] }
    func getAccount(id: String) async throws -> Account? { nil }
    func createAccount(_ account: Account) async throws {}
    func createAccounts(_ accounts: [Account]) async throws {}
    func updateAccount(_ account: Account) async throws {}
    func deleteAccount(id: String) async throws {}
    func getTotalBalance(baseCurrency: String) async throws -> Money { Money(amount: 0, currencyCode: baseCurrency) }
}

final class MockTransactionRepository: TransactionRepository {
    var transactionsPublisher: AnyPublisher<[Transaction], Never> {
        PassthroughSubject().eraseToAnyPublisher()
    }
    func getTransactions() async throws -> [Transaction] { [] }
    func getTransactions(from startDate: Date, to endDate: Date) async throws -> [Transaction] { [] }
    func getTransactions(accountId: String) async throws -> [Transaction] { [] }
    func getTransactions(categoryId: String) async throws -> [Transaction] { [] }
    func getTransactions(predicates: [TransactionPredicate]) async throws -> [Transaction] { [] }
    func countTransactions() async throws -> Int { 0 }
    func getTransaction(id: String) async throws -> Transaction? { nil }
    func getTransactions(ids: [String]) async throws -> [Transaction] { [] }
    func searchTransactions(query: String) async throws -> [Transaction] { [] }
    func createTransaction(_ transaction: Transaction) async throws {}
    func updateTransaction(_ transaction: Transaction) async throws {}
    func deleteTransaction(id: String) async throws {}
    func performBatch(_ operations: [TransactionBatchOperation], onProgress: (@Sendable (Int, Int) -> Void)?) async throws {}
}

final class MockBudgetLineRepository: BudgetLineRepository {
    private(set) var refreshCount = 0

    var budgetLinesPublisher: AnyPublisher<[BudgetLine], Never> {
        PassthroughSubject().eraseToAnyPublisher()
    }
    func getBudgetLines() async throws -> [BudgetLine] { [] }
    func saveBudgetLines(
        _ upserts: [BudgetLine],
        deletingIds deletedIds: [String]
    ) async throws {}
    func deleteAllBudgetLines() async throws {}
    func refresh() async { refreshCount += 1 }
}

final class MockMerchantCategoryRepository: MerchantCategoryRepository {
    private(set) var refreshCount = 0

    var merchantCategoriesPublisher: AnyPublisher<[MerchantCategory], Never> {
        PassthroughSubject().eraseToAnyPublisher()
    }
    func getMerchantCategories() async throws -> [MerchantCategory] { [] }
    func getMerchantCategory(merchant: String) async throws -> MerchantCategory? { nil }
    func saveMerchantCategory(_ mapping: MerchantCategory) async throws {}
    func deleteMerchantCategory(id: String) async throws {}
    func refresh() async { refreshCount += 1 }
}

final class MockFavoriteRepository: FavoriteRepository {
    var favoritesPublisher: AnyPublisher<[Favorite], Never> {
        PassthroughSubject().eraseToAnyPublisher()
    }
    func getFavorites() async throws -> [Favorite] { [] }
    func getFavorite(id: String) async throws -> Favorite? { nil }
    func createFavorite(_ favorite: Favorite) async throws {}
    func updateFavorite(_ favorite: Favorite) async throws {}
    func deleteFavorite(id: String) async throws {}
    func deleteAllFavorites() async throws {}
}
