import Analytics
import CoreDomain
@testable import SQLiteStore
import XCTest

/// Account balances after transaction writes. The balance is computed from the transactions on every
/// read, so these write through `TransactionRepositorySQLiteImpl` and read `transactionsBalance` (and
/// the total) from `AccountRepositorySQLiteImpl`. Ports of the scenarios of the old
/// `AccountBalanceSyncServiceTests`.
@MainActor
final class AccountBalanceTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUp() async throws {
        try await super.setUp()
        let store = try LocalStore.inMemory()
        transactions = TransactionRepositorySQLiteImpl(
            store: store,
            automergeStorage: MockSyncableStorage(),
            analytics: NoOpAnalyticsService()
        )
        accounts = AccountRepositorySQLiteImpl(
            store: store,
            automergeStorage: MockSyncableStorage(),
            analytics: NoOpAnalyticsService()
        )
    }

    override func tearDown() async throws {
        transactions = nil
        accounts = nil
        try await super.tearDown()
    }

    // MARK: - Create

    func test_create_expense_decreasesBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await transactions.createTransaction(.expense(amount: 250, accountId: "acc-1"))

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 750)
    }

    func test_create_income_increasesBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 500)

        try await transactions.createTransaction(.income(amount: 300, accountId: "acc-1"))

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 800)
    }

    func test_create_transfer_adjustsBothAccounts() async throws {
        try await insertAccount("from", initialBalance: 1_000)
        try await insertAccount("to", initialBalance: 200)

        try await transactions.createTransaction(.transfer(amount: 400, fromAccountId: "from", toAccountId: "to"))

        let from = try await totalBalance("from")
        let to = try await totalBalance("to")
        XCTAssertEqual(from, 600)
        XCTAssertEqual(to, 600)
    }

    func test_create_transfer_usesToAmountWhenDifferent() async throws {
        try await insertAccount("from", initialBalance: 1_000)
        try await insertAccount("to", initialBalance: 0)

        // 500 USD sent, 450 EUR received (exchange rate scenario)
        try await transactions.createTransaction(.transfer(amount: 500, fromAccountId: "from", toAccountId: "to", toAmount: 450))

        let from = try await totalBalance("from")
        let to = try await totalBalance("to")
        XCTAssertEqual(from, 500)
        XCTAssertEqual(to, 450)
    }

    func test_create_transfer_withoutReceivedAmount_usesSentAmount() async throws {
        try await insertAccount("from", initialBalance: 1_000)
        try await insertAccount("to", initialBalance: 0)
        try await transactions.createTransaction(
            Transaction(
                id: "legacy", type: .transfer, fromAmount: 120, toAmount: 0,
                fromAccountId: "from", toAccountId: "to"
            )
        )

        let to = try await totalBalance("to")
        XCTAssertEqual(to, 120)
    }

    func test_batchCreate_manyFractionalAmounts_balanceIsExact() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        let operations = (0..<10_000).map { _ in TransactionBatchOperation.create(.expense(amount: 0.1, accountId: "acc-1")) }

        try await transactions.performBatch(operations)

        // A Double running sum of 10,000 × 0.1 drifts by ~1e-10; integer amounts stay exact.
        let account = try await accounts.getAccount(id: "acc-1")
        XCTAssertEqual(account?.transactionsBalance, -1_000)
        XCTAssertEqual(account?.totalBalance, .zero)
    }

    func test_create_draft_doesNotAffectBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await transactions.createTransaction(.expense(amount: 100, accountId: "acc-1", isDraft: true))

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_000, "Draft transactions must not affect balance")
    }

    func test_create_unknownAccount_doesNotThrowAndTouchesNoAccount() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await transactions.createTransaction(.expense(amount: 100, accountId: "ghost"))

        let all = try await accounts.getAccounts()
        XCTAssertEqual(all.map(\.id), ["acc-1"])
        XCTAssertEqual(all.first?.totalBalance, 1_000)
    }

    // MARK: - Delete

    func test_delete_expense_increasesBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.createTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1"))

        try await transactions.deleteTransaction(id: "tx")

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_000)
    }

    func test_delete_income_decreasesBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 500)
        try await transactions.createTransaction(.income(id: "tx", amount: 200, accountId: "acc-1"))

        try await transactions.deleteTransaction(id: "tx")

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 500)
    }

    func test_delete_transfer_undoesBothAccounts() async throws {
        try await insertAccount("from", initialBalance: 1_000)
        try await insertAccount("to", initialBalance: 200)
        try await transactions.createTransaction(.transfer(id: "tx", amount: 400, fromAccountId: "from", toAccountId: "to"))

        try await transactions.deleteTransaction(id: "tx")

        let from = try await totalBalance("from")
        let to = try await totalBalance("to")
        XCTAssertEqual(from, 1_000)
        XCTAssertEqual(to, 200)
    }

    func test_delete_draft_doesNotAffectBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.createTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1", isDraft: true))

        try await transactions.deleteTransaction(id: "tx")

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_000)
    }

    func test_batchDelete_restoresBalances() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.performBatch([
            .create(.expense(id: "e", amount: 100, accountId: "acc-1")),
            .create(.income(id: "i", amount: 40, accountId: "acc-1"))
        ])
        let afterCreate = try await totalBalance("acc-1")
        XCTAssertEqual(afterCreate, 940)

        try await transactions.performBatch([.delete(id: "e"), .delete(id: "i")])

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_000)
    }

    // MARK: - Update

    func test_update_amountChange_adjustsDelta() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.createTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1"))

        try await transactions.updateTransaction(.expense(id: "tx", amount: 150, accountId: "acc-1"))

        // The old 100 is reverted, 150 applied.
        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 850)
    }

    func test_update_accountChange_movesBalanceDelta() async throws {
        try await insertAccount("src", initialBalance: 1_000)
        try await insertAccount("dst", initialBalance: 500)
        try await transactions.createTransaction(.expense(id: "tx", amount: 100, accountId: "src"))

        try await transactions.updateTransaction(.expense(id: "tx", amount: 100, accountId: "dst"))

        let src = try await totalBalance("src")
        let dst = try await totalBalance("dst")
        XCTAssertEqual(src, 1_000) // 100 reverted
        XCTAssertEqual(dst, 400) // 100 applied
    }

    func test_update_draftToNonDraft_appliesBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.createTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1", isDraft: true))

        try await transactions.updateTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1", isDraft: false))

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 900)
    }

    func test_update_nonDraftToDraft_revertsBalance() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.createTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1", isDraft: false))

        try await transactions.updateTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1", isDraft: true))

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_000)
    }

    func test_update_expenseToIncome_flipsTheSign() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.createTransaction(.expense(id: "tx", amount: 100, accountId: "acc-1"))

        try await transactions.updateTransaction(.income(id: "tx", amount: 100, accountId: "acc-1"))

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_100)
    }

    func test_update_transferAmountsAndAccounts_moveBothLegs() async throws {
        try await insertAccount("a", initialBalance: 1_000)
        try await insertAccount("b", initialBalance: 0)
        try await insertAccount("c", initialBalance: 0)
        try await transactions.createTransaction(.transfer(id: "tx", amount: 500, fromAccountId: "a", toAccountId: "b", toAmount: 450))

        try await transactions.updateTransaction(.transfer(id: "tx", amount: 300, fromAccountId: "a", toAccountId: "c", toAmount: 270))

        let balances = try await accounts.getAccounts().map(\.totalBalance)
        XCTAssertEqual(balances, [700, 0, 270])
    }

    // MARK: - Computed from scratch (old recalculateBalance / recalculateAllBalances scenarios)

    func test_balance_sumsMixedTransactions() async throws {
        try await insertAccount("acc-1", initialBalance: 500)
        try await transactions.createTransaction(.expense(amount: 200, accountId: "acc-1"))
        try await transactions.createTransaction(.income(amount: 100, accountId: "acc-1"))

        // 500 (initial) - 200 (expense) + 100 (income) = 400
        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 400)
    }

    func test_balance_excludesDraftTransactions() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.createTransaction(.expense(amount: 500, accountId: "acc-1", isDraft: true))

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_000, "Draft transactions must be excluded")
    }

    func test_balance_includesTransferToAccount() async throws {
        try await insertAccount("to-acc", initialBalance: 0)
        try await transactions.createTransaction(.transfer(amount: 300, fromAccountId: "other", toAccountId: "to-acc"))

        let total = try await totalBalance("to-acc")
        XCTAssertEqual(total, 300)
    }

    func test_balance_everyAccountIsComputed() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await insertAccount("acc-2", initialBalance: 500)
        try await transactions.createTransaction(.expense(amount: 100, accountId: "acc-1"))
        try await transactions.createTransaction(.income(amount: 200, accountId: "acc-2"))

        let all = try await accounts.getAccounts()
        XCTAssertEqual(all.map(\.totalBalance), [900, 700])
    }

    func test_balance_unknownAccount_isNil() async throws {
        let account = try await accounts.getAccount(id: "nonexistent")
        XCTAssertNil(account)
    }

    func test_balance_noAccounts_isEmpty() async throws {
        let all = try await accounts.getAccounts()
        XCTAssertTrue(all.isEmpty)
    }

    // MARK: - Split transactions: each part counts

    func test_create_splitPart_countsItsAmount() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await transactions.createTransaction(
            Transaction(id: "part-1", type: .expense, fromAmount: 100, toAmount: 0, fromAccountId: "acc-1", toAccountId: "", groupId: "group-1")
        )

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 900, "a split is stored as its parts only, so each part moves the balance")
    }

    func test_batchCreate_split_countsThePartsOnce() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)

        try await transactions.performBatch(splitGroup())

        let account = try await accounts.getAccount(id: "acc-1")
        XCTAssertEqual(account?.transactionsBalance, -30)
        let balances = try await accounts.getAccounts().map(\.totalBalance)
        XCTAssertEqual(balances, [970])
    }

    func test_deletePart_removesOnlyItsAmount() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.performBatch(splitGroup())

        try await transactions.deleteTransaction(id: "c1")

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 980)
    }

    func test_deleteEveryPart_revertsTheWholeSplit() async throws {
        try await insertAccount("acc-1", initialBalance: 1_000)
        try await transactions.performBatch(splitGroup())

        try await transactions.performBatch([.delete(id: "c1"), .delete(id: "c2")])

        let total = try await totalBalance("acc-1")
        XCTAssertEqual(total, 1_000)
    }

    // MARK: - Private Variables

    private var transactions: TransactionRepositorySQLiteImpl!
    private var accounts: AccountRepositorySQLiteImpl!
}

// MARK: - Private Methods

private extension AccountBalanceTests {
    func insertAccount(_ id: String, initialBalance: Amount) async throws {
        try await accounts.createAccount(.fixture(id: id, initialBalance: initialBalance))
    }

    func totalBalance(_ accountId: String) async throws -> Amount {
        let account = try await accounts.getAccount(id: accountId)
        return try XCTUnwrap(account).totalBalance
    }

    /// A split of 30 into two parts, 10 and 20.
    func splitGroup() -> [TransactionBatchOperation] {
        [
            .create(Transaction(
                id: "c1", type: .expense, fromAmount: 10, toAmount: 0,
                fromAccountId: "acc-1", toAccountId: "", groupId: "g"
            )),
            .create(Transaction(
                id: "c2", type: .expense, fromAmount: 20, toAmount: 0,
                fromAccountId: "acc-1", toAccountId: "", groupId: "g"
            ))
        ]
    }
}
