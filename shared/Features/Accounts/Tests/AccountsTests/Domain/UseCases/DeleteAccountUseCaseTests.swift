import AccountsApi
import CoreDomain
import XCTest
@testable import Accounts

final class DeleteAccountUseCaseTests: XCTestCase {
    var sut: DeleteAccountUseCaseImpl!
    var mockTransactions: MockTransactionRepository!
    var mockAccounts: MockAccountRepository!

    override func setUp() {
        super.setUp()
        mockTransactions = MockTransactionRepository()
        mockAccounts = MockAccountRepository()
        sut = DeleteAccountUseCaseImpl(
            transactionRepository: mockTransactions,
            accountRepository: mockAccounts
        )
    }

    override func tearDown() {
        sut = nil
        mockTransactions = nil
        mockAccounts = nil
        super.tearDown()
    }

    func testExecute_DeletesAllTransactionsTouchingAccount_ThenDeletesAccount() async throws {
        let accountA = "acc-a"
        let accountB = "acc-b"
        mockAccounts.accountsToReturn = [
            Account(id: accountA, name: "A", type: .cash, currencyCode: "USD"),
            Account(id: accountB, name: "B", type: .cash, currencyCode: "USD")
        ]

        let txExpense = Transaction(id: "t1", type: .expense, fromAmount: 10, toAmount: 0, fromAccountId: accountA, toAccountId: "")
        let txIncome = Transaction(id: "t2", type: .income, fromAmount: 0, toAmount: 50, fromAccountId: "", toAccountId: accountA)
        let txTransfer = Transaction(
            id: "t3",
            type: .transfer,
            fromAmount: 20,
            toAmount: 20,
            fromAccountId: accountA,
            toAccountId: accountB
        )
        let otherAccountTx = Transaction(id: "t4", type: .expense, fromAmount: 5, toAmount: 0, fromAccountId: accountB, toAccountId: "")
        mockTransactions.transactions = [txExpense, txIncome, txTransfer, otherAccountTx]

        try await sut.execute(accountId: accountA)

        XCTAssertEqual(Set(mockTransactions.deletedIds), Set(["t1", "t2", "t3"]))
        XCTAssertEqual(mockTransactions.transactions.map(\.id), ["t4"])
        XCTAssertEqual(mockAccounts.deletedAccountIds, [accountA])
    }

    func testExecute_WhenNoTransactions_DeletesAccountOnly() async throws {
        let accountId = "solo"
        mockAccounts.accountsToReturn = [Account(id: accountId, name: "Solo", type: .cash, currencyCode: "USD")]
        mockTransactions.transactions = []

        try await sut.execute(accountId: accountId)

        XCTAssertTrue(mockTransactions.deletedIds.isEmpty)
        XCTAssertEqual(mockAccounts.deletedAccountIds, [accountId])
    }
}
