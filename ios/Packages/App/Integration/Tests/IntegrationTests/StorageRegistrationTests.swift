import AutomergeStore
import Combine
import CoreDomain
import FactoryKit
import SQLiteStore
import StorageApi
import XCTest
@testable import Integration

/// The storage registrations of the composition root (`Container+StorageRegistration`): every
/// StorageApi key resolves to its implementation without an explicit registration call, because Factory
/// runs `autoRegister()` before the first resolve, also after a reset.
@MainActor
final class StorageRegistrationTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        Container.shared.reset()
        // Test classes run in parallel: don't share the store's file on disk (ADR 0056).
        let store = try LocalStore.inMemory()
        Container.shared.localStore.register { store }
    }

    override func tearDown() {
        Container.shared.reset()
        super.tearDown()
    }

    func testRepositoryKeys_resolveTheSQLiteRepositories() {
        let container = Container.shared

        XCTAssertTrue(container.accountRepository() is AccountRepositorySQLiteImpl)
        XCTAssertTrue(container.categoryRepository() is CategoryRepositorySQLiteImpl)
        XCTAssertTrue(container.budgetLineRepository() is BudgetLineRepositorySQLiteImpl)
        XCTAssertTrue(container.merchantCategoryRepository() is MerchantCategoryRepositorySQLiteImpl)
        XCTAssertTrue(container.favoriteRepository() is FavoriteRepositorySQLiteImpl)
        XCTAssertTrue(container.draftRepository() is DraftRepositorySQLiteImpl)
        XCTAssertTrue(container.recurringRuleRepository() is RecurringRuleRepositorySQLiteImpl)
        XCTAssertTrue(container.recurringReminderRepository() is RecurringReminderRepositorySQLiteImpl)
        XCTAssertTrue(container.tagRepository() is TagRepositorySQLiteImpl)
        XCTAssertTrue(container.transactionRepository() is TransactionRepositorySQLiteImpl)
    }

    func testDocumentKeys_resolveOneAutomergeStore() {
        let container = Container.shared
        let store = container.automergeStoreImpl()

        XCTAssertTrue((container.syncableStorage() as AnyObject) === store)
        XCTAssertTrue((container.cloudSharingStorage() as AnyObject) === store)
        XCTAssertTrue((container.automergeStore() as AnyObject) === store)
        let inspector = container.spaceFileInspector()
        XCTAssertTrue(inspector === container.spaceFileInspector(), "the key is a singleton")
        XCTAssertEqual(String(describing: type(of: inspector)), "SpaceFileInspector")
        XCTAssertTrue(container.documentRecovery() is DocumentRecoveryService)
    }

    /// The store and the inspector must see the same link (bookmark), so they share one provider (ADR 0073).
    func testSpaceFileProvider_isOneAppleProvider() {
        let container = Container.shared
        let provider = container.spaceFileProvider()

        XCTAssertTrue(provider === container.spaceFileProvider(), "the key is a singleton")
        XCTAssertEqual(String(describing: type(of: provider)), "AppleSpaceFileProvider")
    }

    func testRegistrations_runAgainAfterReset() {
        _ = Container.shared.tagRepository()
        Container.shared.reset()

        XCTAssertTrue(Container.shared.tagRepository() is TagRepositorySQLiteImpl)
    }

    func testMockRegisteredAfterReset_replacesTheRegistration() {
        defer { Container.shared.tagRepository.reset(.scope) }

        Container.shared.tagRepository.register { TagRepositoryStub() }

        XCTAssertTrue(Container.shared.tagRepository() is TagRepositoryStub)
    }
}

private final class TagRepositoryStub: TagRepository {
    // MARK: - Public Variables

    var tagUsagePublisher: AnyPublisher<[TagUsage], Never> { Empty().eraseToAnyPublisher() }

    // MARK: - Public Methods

    func getAllTags() async throws -> [String] { [] }
    func addTag(_ name: String) async throws {}
    func saveAll(_ tags: [String]) async throws {}
    func deleteTag(_ name: String) async throws {}
    func tagUsage() async throws -> [TagUsage] { [] }
    func renameTag(_ name: String, to newName: String) async throws {}
    func removeTag(_ name: String) async throws {}
}
