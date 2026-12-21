import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
@testable import SQLiteStore
import XCTest

@MainActor
final class AccountRepositorySQLiteImplTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        mockStorage = MockSyncableStorage()
        sut = AccountRepositorySQLiteImpl(
            store: try LocalStore.inMemory(),
            automergeStorage: mockStorage,
            analytics: NoOpAnalyticsService()
        )
    }

    override func tearDown() async throws {
        cancellables.removeAll()
        sut = nil
        mockStorage = nil
        try await super.tearDown()
    }

    // MARK: - createAccount

    func test_createAccount_persistsAccount() async throws {
        let account = Account.fixture(id: "acc-1", name: "Savings")

        try await sut.createAccount(account)

        let fetched = try await sut.getAccount(id: "acc-1")
        XCTAssertNotNil(fetched)
        XCTAssertEqual(fetched?.name, "Savings")
    }

    func test_createAccount_callsAutomergeSave() async throws {
        let account = Account.fixture(id: "acc-2")

        try await sut.createAccount(account)

        XCTAssertEqual(mockStorage.saveCallCount, 1)
        XCTAssertEqual(mockStorage.savedIds.last, "acc-2")
    }

    func test_createAccount_publisherEmitsUpdatedList() async throws {
        var received: [[Account]] = []
        sut.accountsPublisher
            .dropFirst() // skip initial empty emission
            .sink { received.append($0) }
            .store(in: &cancellables)

        try await sut.createAccount(.fixture(id: "acc-3", name: "Cash"))

        XCTAssertFalse(received.isEmpty)
        XCTAssertTrue(received.last?.contains(where: { $0.id == "acc-3" }) == true)
    }

    // MARK: - getAccount

    func test_getAccount_returnsNilForMissingId() async throws {
        let result = try await sut.getAccount(id: "nonexistent")
        XCTAssertNil(result)
    }

    func test_getAccount_returnsCorrectAccount() async throws {
        try await sut.createAccount(.fixture(id: "acc-4", name: "Investment"))

        let result = try await sut.getAccount(id: "acc-4")
        XCTAssertEqual(result?.name, "Investment")
    }

    // MARK: - getAccounts

    func test_getAccounts_returnsAllAccounts() async throws {
        try await sut.createAccount(.fixture(id: "a1"))
        try await sut.createAccount(.fixture(id: "a2"))
        try await sut.createAccount(.fixture(id: "a3"))

        let accounts = try await sut.getAccounts()
        let ids = Set(accounts.map(\.id))

        XCTAssertEqual(ids, ["a1", "a2", "a3"])
    }

    func test_getAccounts_emptyStoreReturnsEmpty() async throws {
        let accounts = try await sut.getAccounts()
        XCTAssertTrue(accounts.isEmpty)
    }

    // MARK: - updateAccount

    func test_updateAccount_persistsNewName() async throws {
        let original = Account.fixture(id: "acc-u", name: "Old Name")
        try await sut.createAccount(original)

        var updated = original
        updated.name = "New Name"
        try await sut.updateAccount(updated)

        let fetched = try await sut.getAccount(id: "acc-u")
        XCTAssertEqual(fetched?.name, "New Name")
    }

    func test_updateAccount_callsAutomergeSave() async throws {
        let account = Account.fixture(id: "acc-us")
        try await sut.createAccount(account)
        let savesAfterCreate = mockStorage.saveCallCount

        try await sut.updateAccount(account)

        XCTAssertEqual(mockStorage.saveCallCount, savesAfterCreate + 1)
    }

    func test_updateAccount_onNonexistentId_insertsNewAccount() async throws {
        // updateAccount upserts; if no existing row it just inserts
        let account = Account.fixture(id: "new-acc", name: "Ghost")
        try await sut.updateAccount(account)

        let fetched = try await sut.getAccount(id: "new-acc")
        XCTAssertEqual(fetched?.name, "Ghost")
    }

    // MARK: - deleteAccount

    func test_deleteAccount_removesAccount() async throws {
        try await sut.createAccount(.fixture(id: "del-1"))

        try await sut.deleteAccount(id: "del-1")

        let fetched = try await sut.getAccount(id: "del-1")
        XCTAssertNil(fetched)
    }

    func test_deleteAccount_callsAutomergeDelete() async throws {
        try await sut.createAccount(.fixture(id: "del-2"))

        try await sut.deleteAccount(id: "del-2")

        XCTAssertEqual(mockStorage.deletedIds.last, "del-2")
    }

    func test_deleteAccount_onNonexistentId_doesNotThrow() async throws {
        await XCTAssertNoThrowAsync(try await sut.deleteAccount(id: "ghost-id"))
    }

    // MARK: - getTotalBalance

    func test_getTotalBalance_sumsIncludedAccounts() async throws {
        try await sut.createAccount(.fixture(id: "b1", initialBalance: 1_000, isIncludedInTotal: true))
        try await sut.createAccount(.fixture(id: "b2", initialBalance: 500, isIncludedInTotal: true))
        try await sut.createAccount(.fixture(id: "b3", initialBalance: 999, isIncludedInTotal: false))

        let total = try await sut.getTotalBalance(baseCurrency: "USD")

        XCTAssertEqual(total.amount, 1_500)
        XCTAssertEqual(total.currencyCode, "USD")
    }

    func test_getTotalBalance_excludesNonIncludedAccounts() async throws {
        try await sut.createAccount(.fixture(id: "skip", initialBalance: 10_000, isIncludedInTotal: false))

        let total = try await sut.getTotalBalance(baseCurrency: "EUR")

        XCTAssertEqual(total.amount, 0)
    }

    // MARK: - accountsPublisher

    func test_accountsPublisher_emitsInitialValueOnSubscription() {
        var received: [[Account]]? = nil
        sut.accountsPublisher
            .first()
            .sink { received = [$0] }
            .store(in: &cancellables)

        // CurrentValueSubject emits synchronously on subscription
        XCTAssertNotNil(received)
    }

    func test_accountsPublisher_emitsAfterSave() async throws {
        var allEmissions: [[Account]] = []
        sut.accountsPublisher
            .sink { allEmissions.append($0) }
            .store(in: &cancellables)

        try await sut.createAccount(.fixture(id: "pub-acc", name: "Publisher Test"))

        // Should have at least the initial emission + 1 post-save emission
        XCTAssertGreaterThanOrEqual(allEmissions.count, 2)
        let lastIds = allEmissions.last?.map(\.id) ?? []
        XCTAssertTrue(lastIds.contains("pub-acc"))
    }

    // MARK: - Private Variables

    private var mockStorage: MockSyncableStorage!
    private var sut: AccountRepositorySQLiteImpl!
    private var cancellables = Set<AnyCancellable>()
}

// MARK: - Async XCTAssertNoThrow helper

private func XCTAssertNoThrowAsync(
    _ expression: @autoclosure () async throws -> some Any,
    _ message: String = "",
    file: StaticString = #filePath,
    line: UInt = #line
) async {
    do {
        _ = try await expression()
    } catch {
        XCTFail("Unexpected throw: \(error). \(message)", file: file, line: line)
    }
}
