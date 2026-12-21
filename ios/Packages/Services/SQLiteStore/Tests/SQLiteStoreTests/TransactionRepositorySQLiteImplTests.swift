import Analytics
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
@testable import SQLiteStore
import StorageApi
import XCTest

@MainActor
final class TransactionRepositorySQLiteImplTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        store = try LocalStore.inMemory()
        mockStorage = MockSyncableStorage()
        sut = TransactionRepositorySQLiteImpl(
            store: store,
            automergeStorage: mockStorage,
            analytics: NoOpAnalyticsService()
        )
        accounts = AccountRepositorySQLiteImpl(
            store: store,
            automergeStorage: MockSyncableStorage(),
            analytics: NoOpAnalyticsService()
        )
    }

    override func tearDown() async throws {
        cancellables.removeAll()
        sut = nil
        accounts = nil
        mockStorage = nil
        store = nil
        try await super.tearDown()
    }

    // MARK: - Tags

    func testCreateAndUpdateNormalizeTagsInStoreAndDocument() async throws {
        try await insertAccount("acc-1")
        var transaction = Transaction.expense(id: "tx-tags", amount: 5, accountId: "acc-1")
        transaction.tags = ["  Coffee\n", "coffee", " "]

        try await sut.createTransaction(transaction)

        let created = try await sut.getTransaction(id: "tx-tags")
        XCTAssertEqual(created?.tags, ["coffee"])
        XCTAssertEqual((mockStorage.savedEntities.last as? Transaction)?.tags, ["coffee"])

        transaction.tags = ["Road Trip"]
        try await sut.updateTransaction(transaction)

        let updated = try await sut.getTransaction(id: "tx-tags")
        XCTAssertEqual(updated?.tags, ["road trip"])
        XCTAssertEqual((mockStorage.savedEntities.last as? Transaction)?.tags, ["road trip"])
    }

    func testTagFilterFindsEveryPartOfATaggedSplit() async throws {
        try await insertAccount("acc-1")
        let operations = groupCreation(groupId: "split", partIds: ["split-1", "split-2"], tags: ["trip"])
        try await sut.performBatch(operations, onProgress: nil)
        try await sut.createTransaction(.expense(id: "plain", amount: 5, accountId: "acc-1"))

        let found = try await sut.getTransactions(predicates: [.tagContains("trip")])

        XCTAssertEqual(Set(found.map(\.id)), ["split-1", "split-2"])
    }

    func testCategoryReassignmentPreservesFieldsAndSkipsChangedOrMissingRows() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "tx-link", amount: 42, accountId: "acc-1", categoryId: "target", notes: "Latest note"))
        try await sut.performBatch([
            .reassignCategory(id: "tx-link", expectedCategoryId: "target", replacementCategoryId: "original"),
            .reassignCategory(id: "missing", expectedCategoryId: nil, replacementCategoryId: "original")
        ])
        let restored = try await sut.getTransaction(id: "tx-link")
        XCTAssertEqual(restored?.categoryId, "original")
        XCTAssertEqual(restored?.notes, "Latest note")
        XCTAssertEqual(restored?.fromAmount, 42)
        try await sut.performBatch([.reassignCategory(id: "tx-link", expectedCategoryId: "target", replacementCategoryId: nil)])
        let unchanged = try await sut.getTransaction(id: "tx-link")
        XCTAssertEqual(unchanged?.categoryId, "original")
        let missing = try await sut.getTransaction(id: "missing")
        XCTAssertNil(missing)
    }

    // MARK: - createTransaction / getTransaction

    func test_createTransaction_persistsAndIsRetrievable() async throws {
        try await insertAccount("acc-1")
        let tx = Transaction.expense(id: "tx-1", amount: 50, accountId: "acc-1")

        try await sut.createTransaction(tx)

        let fetchedOpt = try await sut.getTransaction(id: "tx-1")
        let fetched = try XCTUnwrap(fetchedOpt)
        XCTAssertEqual(fetched.fromAmount, 50)
        XCTAssertEqual(fetched.type, .expense)
    }

    func test_createTransaction_callsAutomergeSave() async throws {
        try await insertAccount("acc-1")

        try await sut.createTransaction(.expense(id: "tx-2", amount: 100, accountId: "acc-1"))

        XCTAssertEqual(mockStorage.savedIds.last, "tx-2")
    }

    func test_createTransaction_expense_decreasesAccountBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await sut.createTransaction(.expense(id: "tx-3", amount: 250, accountId: "acc-1"))

        let accountBalance = try await totalBalance(of: "acc-1")
        XCTAssertEqual(accountBalance, 750)
    }

    func test_createTransaction_income_increasesAccountBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 500)

        try await sut.createTransaction(.income(id: "tx-4", amount: 200, accountId: "acc-1"))

        let accountBalance = try await totalBalance(of: "acc-1")
        XCTAssertEqual(accountBalance, 700)
    }

    func test_createTransaction_transfer_adjustsBothAccounts() async throws {
        try await insertAccount("from", initialBalance: 1_000)
        try await insertAccount("to", initialBalance: 0)

        try await sut.createTransaction(.transfer(amount: 300, fromAccountId: "from", toAccountId: "to"))

        let fromBalance = try await totalBalance(of: "from")
        XCTAssertEqual(fromBalance, 700)
        let toBalance = try await totalBalance(of: "to")
        XCTAssertEqual(toBalance, 300)
    }

    func test_createTransaction_draft_doesNotAffectBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await sut.createTransaction(.expense(id: "draft", amount: 500, accountId: "acc-1", isDraft: true))

        let accountBalance = try await totalBalance(of: "acc-1")
        XCTAssertEqual(accountBalance, 1_000)
    }

    func test_getTransaction_returnsNilForUnknownId() async throws {
        let result = try await sut.getTransaction(id: "nope")
        XCTAssertNil(result)
    }

    // MARK: - getTransactions (all)

    func test_getTransactions_returnsAll() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "t1", amount: 10, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "t2", amount: 20, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "t3", amount: 30, accountId: "acc-1"))

        let all = try await sut.getTransactions()

        XCTAssertEqual(Set(all.map(\.id)), ["t1", "t2", "t3"])
    }

    func test_getTransactions_sortedByDateDescending() async throws {
        try await insertAccount("acc-1")
        let earlier = Date(timeIntervalSinceNow: -3_600)
        let later = Date()

        try await sut.createTransaction(.expense(id: "old", amount: 10, accountId: "acc-1", date: earlier))
        try await sut.createTransaction(.expense(id: "new", amount: 20, accountId: "acc-1", date: later))

        let all = try await sut.getTransactions()

        XCTAssertEqual(all.first?.id, "new")
        XCTAssertEqual(all.last?.id, "old")
    }

    // MARK: - getTransactions(accountId:)

    func test_getTransactions_byAccountId_filtersCorrectly() async throws {
        try await insertAccount("acc-1")
        try await insertAccount("acc-2")
        try await sut.createTransaction(.expense(id: "t-a", amount: 10, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "t-b", amount: 20, accountId: "acc-2"))

        let result = try await sut.getTransactions(accountId: "acc-1")

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "t-a")
    }

    func test_getTransactions_byAccountId_includesTransferDestination() async throws {
        try await insertAccount("src")
        try await insertAccount("dst")
        try await sut.createTransaction(.transfer(id: "tx-transfer", amount: 100, fromAccountId: "src", toAccountId: "dst"))

        let result = try await sut.getTransactions(accountId: "dst")

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "tx-transfer")
    }

    // MARK: - getTransactions(categoryId:)

    func test_getTransactions_byCategoryId_filtersCorrectly() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "cat-tx", amount: 50, accountId: "acc-1", categoryId: "food"))
        try await sut.createTransaction(.expense(id: "other-tx", amount: 30, accountId: "acc-1", categoryId: "transport"))

        let result = try await sut.getTransactions(categoryId: "food")

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "cat-tx")
    }

    func test_getTransactions_byCategoryId_returnsEmptyForMissingCategory() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "t1", amount: 10, accountId: "acc-1"))

        let result = try await sut.getTransactions(categoryId: "nonexistent-cat")

        XCTAssertTrue(result.isEmpty)
    }

    // MARK: - getTransactions(from:to:)

    func test_getTransactions_byDateRange_filtersCorrectly() async throws {
        try await insertAccount("acc-1")
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let inside = base.addingTimeInterval(3_600)
        let outside = base.addingTimeInterval(-3_600)

        try await sut.createTransaction(.expense(id: "in-range", amount: 10, accountId: "acc-1", date: inside))
        try await sut.createTransaction(.expense(id: "out-range", amount: 20, accountId: "acc-1", date: outside))

        let result = try await sut.getTransactions(from: base, to: base.addingTimeInterval(7_200))

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "in-range")
    }

    func test_getTransactions_byDateRange_boundaryDatesAreInclusive() async throws {
        try await insertAccount("acc-1")
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let end = start.addingTimeInterval(3_600)

        try await sut.createTransaction(.expense(id: "at-start", amount: 10, accountId: "acc-1", date: start))
        try await sut.createTransaction(.expense(id: "at-end", amount: 20, accountId: "acc-1", date: end))

        let result = try await sut.getTransactions(from: start, to: end)

        XCTAssertEqual(Set(result.map(\.id)), ["at-start", "at-end"])
    }

    // MARK: - getTransactionDateBounds

    func test_getTransactionDateBounds_isNilWithoutTransactions() async throws {
        let bounds = try await sut.getTransactionDateBounds(predicates: [.isDraft(false)])
        XCTAssertNil(bounds)
    }

    func test_getTransactionDateBounds_returnsEarliestAndLatestMatchingDates() async throws {
        try await insertAccount("acc-1")
        try await insertAccount("acc-2")
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        try await sut.createTransaction(.expense(id: "first", amount: 10, accountId: "acc-1", date: base))
        try await sut.createTransaction(.expense(id: "last", amount: 10, accountId: "acc-1", date: base.addingTimeInterval(86_400)))
        try await sut.createTransaction(.expense(id: "other", amount: 10, accountId: "acc-2", date: base.addingTimeInterval(-86_400)))
        try await sut.createTransaction(.expense(id: "draft", amount: 10, accountId: "acc-1", date: base.addingTimeInterval(9 * 86_400), isDraft: true))

        let all = try await sut.getTransactionDateBounds(predicates: [.isDraft(false)])
        XCTAssertEqual(all, DateInterval(start: base.addingTimeInterval(-86_400), end: base.addingTimeInterval(86_400)), "drafts don't count")

        let oneAccount = try await sut.getTransactionDateBounds(predicates: [.isDraft(false), .accountId("acc-1")])
        XCTAssertEqual(oneAccount, DateInterval(start: base, end: base.addingTimeInterval(86_400)))
    }

    func test_allTimeDateRange_filtersNothingOut() async throws {
        try await insertAccount("acc-1")
        let old = Date(timeIntervalSince1970: 0)
        try await sut.createTransaction(.expense(id: "old", amount: 10, accountId: "acc-1", date: old))
        try await sut.createTransaction(.expense(id: "new", amount: 10, accountId: "acc-1"))

        let result = try await sut.getTransactions(predicates: [.dateInRange(from: .distantPast, to: .distantFuture)])

        XCTAssertEqual(Set(result.map(\.id)), ["old", "new"])
    }

    // MARK: - getTransactions(predicates:)

    func test_getTransactions_predicates_transactionIdShortCircuits() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "target", amount: 99, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "other", amount: 1, accountId: "acc-1"))

        let result = try await sut.getTransactions(predicates: [.transactionId("target")])

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "target")
    }

    func test_getTransactions_predicates_accountAndTypeCombined() async throws {
        try await insertAccount("acc-1")
        try await insertAccount("acc-2")
        try await sut.createTransaction(.expense(id: "acc1-expense", amount: 10, accountId: "acc-1"))
        try await sut.createTransaction(.income(id: "acc1-income", amount: 20, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "acc2-expense", amount: 30, accountId: "acc-2"))

        let result = try await sut.getTransactions(predicates: [
            .accountId("acc-1"),
            .transactionType(.expense)
        ])

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "acc1-expense")
    }

    func test_getTransactions_predicates_categoryIdIn() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "food-tx", amount: 10, accountId: "acc-1", categoryId: "food"))
        try await sut.createTransaction(.expense(id: "travel-tx", amount: 20, accountId: "acc-1", categoryId: "travel"))
        try await sut.createTransaction(.expense(id: "other-tx", amount: 30, accountId: "acc-1", categoryId: "utilities"))

        let result = try await sut.getTransactions(predicates: [
            .categoryIdIn(["food", "travel"])
        ])

        XCTAssertEqual(Set(result.map(\.id)), ["food-tx", "travel-tx"])
    }

    func test_getTransactions_predicates_transactionTypes() async throws {
        try await insertAccount("acc-1")
        try await insertAccount("acc-2")
        try await sut.createTransaction(.expense(id: "e1", amount: 10, accountId: "acc-1"))
        try await sut.createTransaction(.income(id: "i1", amount: 20, accountId: "acc-1"))
        try await sut.createTransaction(.transfer(id: "t1", amount: 30, fromAccountId: "acc-1", toAccountId: "acc-2"))

        let result = try await sut.getTransactions(predicates: [
            .transactionTypes([.expense, .income])
        ])

        XCTAssertEqual(Set(result.map(\.id)), ["e1", "i1"])
    }

    func test_getTransactions_predicates_emptyPredicatesReturnsAll() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "x1", amount: 10, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "x2", amount: 20, accountId: "acc-1"))

        let result = try await sut.getTransactions(predicates: [])

        XCTAssertEqual(Set(result.map(\.id)), ["x1", "x2"])
    }

    func test_getTransactions_predicates_isDraft() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "posted", amount: 10, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "draft-tx", amount: 20, accountId: "acc-1", isDraft: true))

        let postedOnly = try await sut.getTransactions(predicates: [.isDraft(false)])
        XCTAssertEqual(Set(postedOnly.map(\.id)), ["posted"])

        let draftsOnly = try await sut.getTransactions(predicates: [.isDraft(true)])
        XCTAssertEqual(Set(draftsOnly.map(\.id)), ["draft-tx"])
    }

    func test_getTransactions_predicates_dateRangeAndIsDraftFalse_excludesDraft() async throws {
        try await insertAccount("acc-1")
        let today = Date()
        try await sut.createTransaction(.expense(id: "in-range-posted", amount: 1, accountId: "acc-1", date: today))
        try await sut.createTransaction(.expense(id: "in-range-draft", amount: 2, accountId: "acc-1", date: today, isDraft: true))

        let cal = Calendar.current
        let start = cal.startOfDay(for: today)
        let endOfDay = cal.date(byAdding: DateComponents(day: 1, second: -1), to: start)!

        let result = try await sut.getTransactions(predicates: [
            .dateInRange(from: start, to: endOfDay),
            .isDraft(false)
        ])
        XCTAssertEqual(Set(result.map(\.id)), ["in-range-posted"])
    }

    // MARK: - searchTransactions

    func test_searchTransactions_matchesNotes() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "s1", amount: 10, accountId: "acc-1", notes: "coffee at starbucks"))
        try await sut.createTransaction(.expense(id: "s2", amount: 20, accountId: "acc-1", notes: "gym subscription"))

        let result = try await sut.searchTransactions(query: "coffee")

        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result.first?.id, "s1")
    }

    func test_searchTransactions_returnsEmptyForNoMatch() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "s3", amount: 10, accountId: "acc-1", notes: "groceries"))

        let result = try await sut.searchTransactions(query: "electronics")

        XCTAssertTrue(result.isEmpty)
    }

    func test_searchTransactions_returnsEmptyForTransactionWithoutNotes() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "s4", amount: 10, accountId: "acc-1"))

        let result = try await sut.searchTransactions(query: "anything")

        XCTAssertTrue(result.isEmpty)
    }

    // MARK: - updateTransaction

    func test_updateTransaction_persistsChanges() async throws {
        try await insertAccount("acc-1")
        let original = Transaction.expense(id: "upd-1", amount: 100, accountId: "acc-1")
        try await sut.createTransaction(original)

        var updated = original
        updated.fromAmount = 200
        try await sut.updateTransaction(updated)

        let fetchedOpt = try await sut.getTransaction(id: "upd-1")
        let fetched = try XCTUnwrap(fetchedOpt)
        XCTAssertEqual(fetched.fromAmount, 200)
    }

    func test_updateTransaction_adjustsBalanceDiff() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        let original = Transaction.expense(id: "upd-2", amount: 100, accountId: "acc-1")
        try await sut.createTransaction(original)
        // balance is now 900

        var updated = original
        updated.fromAmount = 150
        try await sut.updateTransaction(updated)
        // revert -100 → 1000, apply -150 → 850

        let accountBalance = try await totalBalance(of: "acc-1")
        XCTAssertEqual(accountBalance, 850)
    }

    func test_updateTransaction_callsAutomergeSave() async throws {
        try await insertAccount("acc-1")
        let tx = Transaction.expense(id: "upd-3", amount: 50, accountId: "acc-1")
        try await sut.createTransaction(tx)
        let savesAfterCreate = mockStorage.saveCallCount

        try await sut.updateTransaction(tx)

        XCTAssertEqual(mockStorage.saveCallCount, savesAfterCreate + 1)
    }

    func test_updateTransaction_changingAccount_movesBalance() async throws {
        try await insertAccount("src", initialBalance: 1_000)
        try await insertAccount("dst", initialBalance: 500)

        let original = Transaction.expense(id: "upd-4", amount: 200, accountId: "src")
        try await sut.createTransaction(original)
        // src: 800

        var updated = original
        updated = Transaction(
            id: original.id,
            type: .expense,
            fromAmount: 200,
            toAmount: 0,
            fromAccountId: "dst",
            toAccountId: ""
        )
        try await sut.updateTransaction(updated)
        // src reverted → 1000; dst applied → 300

        let srcBalance = try await totalBalance(of: "src")
        XCTAssertEqual(srcBalance, 1_000)
        let dstBalance = try await totalBalance(of: "dst")
        XCTAssertEqual(dstBalance, 300)
    }

    // MARK: - Split transactions

    func test_performBatch_deletingEveryPart_deletesThemFromDocumentInOneCall() async throws {
        try await insertAccount("acc-1")
        try await sut.performBatch(groupCreation(groupId: "group", partIds: ["part-1", "part-2"]))

        try await sut.performBatch([.delete(id: "part-1"), .delete(id: "part-2")])

        XCTAssertEqual(mockStorage.deleteBatchCallCount, 1)
        XCTAssertEqual(Set(mockStorage.deletedIds), ["part-1", "part-2"])
        let remaining = try await sut.getTransactions()
        XCTAssertTrue(remaining.isEmpty)
    }

    func test_deletePart_leavesTheOtherPartsAsTheyAre() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await sut.performBatch(groupCreation(groupId: "group", partIds: ["part-1", "part-2", "part-3"]))

        try await sut.deleteTransaction(id: "part-1")

        let remaining = try await sut.getTransactions(predicates: [.groupId("group")])
        XCTAssertEqual(Set(remaining.map(\.id)), ["part-2", "part-3"])
        XCTAssertEqual(Set(mockStorage.deletedIds), ["part-1"], "there is no parent to repair or delete")
        let balance = try await totalBalance(of: "acc-1")
        XCTAssertEqual(balance, 980)
    }

    func test_groupIdPredicate_returnsOnlyThatSplitsParts() async throws {
        try await insertAccount("acc-1")
        try await sut.performBatch(groupCreation(groupId: "group", partIds: ["part-1", "part-2"]))
        try await sut.performBatch(groupCreation(groupId: "other", partIds: ["other-1", "other-2"]))
        try await sut.createTransaction(.expense(id: "plain", amount: 5, accountId: "acc-1"))

        let parts = try await sut.getTransactions(predicates: [.groupId("group")])

        XCTAssertEqual(Set(parts.map(\.id)), ["part-1", "part-2"])
        XCTAssertTrue(parts.allSatisfy { $0.groupId == "group" })
    }

    // MARK: - deleteTransaction

    func test_deleteTransaction_removesTransaction() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "del-tx", amount: 50, accountId: "acc-1"))

        try await sut.deleteTransaction(id: "del-tx")

        let fetched = try await sut.getTransaction(id: "del-tx")
        XCTAssertNil(fetched)
    }

    func test_deleteTransaction_revertsAccountBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await sut.createTransaction(.expense(id: "del-tx2", amount: 300, accountId: "acc-1"))
        // balance: 700

        try await sut.deleteTransaction(id: "del-tx2")
        // reverted: 1000

        let accountBalance = try await totalBalance(of: "acc-1")
        XCTAssertEqual(accountBalance, 1_000)
    }

    func test_deleteTransaction_callsAutomergeDelete() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "del-tx3", amount: 10, accountId: "acc-1"))

        try await sut.deleteTransaction(id: "del-tx3")

        XCTAssertEqual(mockStorage.deletedIds.last, "del-tx3")
    }

    func test_deleteTransaction_onNonexistentId_doesNotThrow() async throws {
        await XCTAssertNoThrowAsync(try await sut.deleteTransaction(id: "ghost"))
    }

    // MARK: - transactionsPublisher

    func test_transactionsPublisher_emitsInitialValueOnSubscription() {
        var received: [[Transaction]]? = nil
        sut.transactionsPublisher
            .first()
            .sink { received = [$0] }
            .store(in: &cancellables)

        XCTAssertNotNil(received)
    }

    func test_transactionsPublisher_emitsAfterCreate() async throws {
        try await insertAccount("acc-1")
        var allEmissions: [[Transaction]] = []
        sut.transactionsPublisher
            .sink { allEmissions.append($0) }
            .store(in: &cancellables)

        try await sut.createTransaction(.expense(id: "pub-tx", amount: 42, accountId: "acc-1"))

        XCTAssertGreaterThanOrEqual(allEmissions.count, 2)
        let lastIds = allEmissions.last?.map(\.id) ?? []
        XCTAssertTrue(lastIds.contains("pub-tx"))
    }

    func test_deleteTransaction_doesNotAffectOtherTransactions() async throws {
        try await insertAccount("acc-1")

        let tx1 = Transaction.expense(id: "tx-1", amount: 50, accountId: "acc-1")
        let tx2 = Transaction.expense(id: "tx-2", amount: 30, accountId: "acc-1")
        try await sut.createTransaction(tx1)
        try await sut.createTransaction(tx2)

        try await sut.deleteTransaction(id: "tx-1")

        let remaining = try await sut.getTransactions()
        XCTAssertEqual(remaining.count, 1)
        XCTAssertEqual(remaining.first?.id, "tx-2")
    }

    // MARK: - performBatch

    func test_performBatch_create_persistsAllTransactions() async throws {
        try await insertAccount("acc-1")

        try await sut.performBatch(groupCreation(groupId: "g", partIds: ["c1", "c2"]))

        let all = try await sut.getTransactions()
        XCTAssertEqual(Set(all.map(\.id)), ["c1", "c2"])
        XCTAssertTrue(all.allSatisfy { $0.groupId == "g" })
    }

    func test_performBatch_createSplit_movesTheBalanceByItsTotal() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await sut.performBatch(groupCreation(groupId: "g", partIds: ["c1", "c2", "c3"]))

        let accountBalance = try await totalBalance(of: "acc-1")
        XCTAssertEqual(accountBalance, 970)
    }

    func test_performBatch_callsAutomergeSaveForEveryCreate() async throws {
        try await insertAccount("acc-1")

        try await sut.performBatch(groupCreation(groupId: "g", partIds: ["c1", "c2"]))

        XCTAssertEqual(Set(mockStorage.savedIds), ["c1", "c2"])
    }

    func test_performBatch_mixedUpdateDeleteAndCreate_commitsAllAtomically() async throws {
        try await insertAccount("acc-1")
        try await sut.performBatch(groupCreation(groupId: "g", partIds: ["c1", "c2"]))
        var updated = Transaction.expense(id: "c2", amount: 20, accountId: "acc-1")
        updated.groupId = "g"
        var added = Transaction.expense(id: "c3", amount: 35, accountId: "acc-1")
        added.groupId = "g"

        try await sut.performBatch([
            .update(updated),
            .delete(id: "c1"),
            .create(added)
        ])

        let all = try await sut.getTransactions(predicates: [.groupId("g")])
        XCTAssertEqual(Set(all.map(\.id)), ["c2", "c3"])
        let fetched = try await sut.getTransaction(id: "c2")
        XCTAssertEqual(try XCTUnwrap(fetched).fromAmount, 20)
    }

    func test_performBatch_empty_isNoOp() async throws {
        try await insertAccount("acc-1")
        try await sut.performBatch([])
        let all = try await sut.getTransactions()
        XCTAssertTrue(all.isEmpty)
        XCTAssertTrue(mockStorage.savedIds.isEmpty)
        XCTAssertTrue(mockStorage.deletedIds.isEmpty)
    }

    // MARK: - getTransactions(ids:) — batch fetch

    func test_getTransactionsByIds_returnsMatchingSubset() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "a", amount: 10, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "b", amount: 20, accountId: "acc-1"))
        try await sut.createTransaction(.expense(id: "c", amount: 30, accountId: "acc-1"))

        let fetched = try await sut.getTransactions(ids: ["a", "c", "missing"])

        XCTAssertEqual(Set(fetched.map(\.id)), ["a", "c"], "Missing ids are skipped, matching ones returned")
    }

    func test_getTransactionsByIds_emptyInput_returnsEmpty() async throws {
        try await insertAccount("acc-1")
        try await sut.createTransaction(.expense(id: "a", amount: 10, accountId: "acc-1"))

        let fetched = try await sut.getTransactions(ids: [])

        XCTAssertTrue(fetched.isEmpty)
    }

    // MARK: - Private Variables

    private var store: LocalStore!
    private var mockStorage: MockSyncableStorage!
    private var sut: TransactionRepositorySQLiteImpl!
    private var accounts: AccountRepositorySQLiteImpl!
    private var cancellables = Set<AnyCancellable>()
}

// MARK: - Private Methods

private extension TransactionRepositorySQLiteImplTests {
    func insertAccount(_ id: String, initialBalance: Amount = 1_000) async throws {
        try await accounts.createAccount(.fixture(id: id, initialBalance: initialBalance))
    }

    /// The account's balance as the account repository reads it: initial balance plus transactions.
    func totalBalance(of accountId: String) async throws -> Amount {
        let account = try await accounts.getAccount(id: accountId)
        return try XCTUnwrap(account).totalBalance
    }

    /// The creates of a split of 10 per part on acc-1.
    func groupCreation(
        groupId: String,
        partIds: [String],
        tags: [String] = []
    ) -> [TransactionBatchOperation] {
        partIds.map { id in
            var part = Transaction.expense(id: id, amount: 10, accountId: "acc-1")
            part.groupId = groupId
            part.tags = tags
            return .create(part)
        }
    }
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
