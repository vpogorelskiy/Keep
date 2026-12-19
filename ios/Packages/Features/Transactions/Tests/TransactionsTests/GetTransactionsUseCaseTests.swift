import XCTest
import CoreDomain
@testable import Transactions

final class GetTransactionsUseCaseTests: XCTestCase {
    var sut: GetTransactionsUseCaseImpl!
    var mockRepository: MockTransactionRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockTransactionRepository()
        sut = GetTransactionsUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Get All Transactions Tests

    func testExecuteReturnsAllTransactions() async throws {
        let transaction1 = Transaction(
            id: "1",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )
        let transaction2 = Transaction(
            id: "2",
            type: .income,
            fromAmount: 0,
            toAmount: 100.0,
            fromAccountId: "",
            toAccountId: "account-2",
            date: Date()
        )
        mockRepository.transactions = [transaction1, transaction2]

        let transactions = try await sut.execute(predicates: [])

        XCTAssertEqual(transactions.count, 2)
        XCTAssertTrue(transactions.contains { $0.id == "1" })
        XCTAssertTrue(transactions.contains { $0.id == "2" })
    }

    func testExecuteReturnsEmptyArrayWhenNoTransactions() async throws {
        mockRepository.transactions = []

        let transactions = try await sut.execute(predicates: [])

        XCTAssertTrue(transactions.isEmpty)
    }

    // MARK: - Get Transactions by Account Tests

    func testExecuteForAccountReturnsOnlyAccountTransactions() async throws {
        let transaction1 = Transaction(
            id: "1",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )
        let transaction2 = Transaction(
            id: "2",
            type: .expense,
            fromAmount: 75.0,
            toAmount: 0,
            fromAccountId: "account-2",
            toAccountId: "",
            date: Date()
        )
        let transaction3 = Transaction(
            id: "3",
            type: .income,
            fromAmount: 0,
            toAmount: 100.0,
            fromAccountId: "",
            toAccountId: "account-1",
            date: Date()
        )
        mockRepository.transactions = [transaction1, transaction2, transaction3]

        let transactions = try await sut.execute(predicates: [.accountId("account-1")])

        XCTAssertEqual(transactions.count, 2)
        XCTAssertTrue(transactions.contains { $0.id == "1" })
        XCTAssertTrue(transactions.contains { $0.id == "3" })
        XCTAssertFalse(transactions.contains { $0.id == "2" })
    }

    func testExecuteForAccountIncludesTransfers() async throws {
        let transfer = Transaction(
            id: "transfer",
            type: .transfer,
            fromAmount: 200.0,
            toAmount: 200.0,
            fromAccountId: "account-1",
            toAccountId: "account-2",
            date: Date()
        )
        mockRepository.transactions = [transfer]

        let transactionsForAccount2 = try await sut.execute(predicates: [.accountId("account-2")])

        XCTAssertEqual(transactionsForAccount2.count, 1)
        XCTAssertEqual(transactionsForAccount2.first?.id, "transfer")
    }

    func testExecuteForAccountReturnsEmptyForNonExistentAccount() async throws {
        let transaction = Transaction(
            id: "1",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )
        mockRepository.transactions = [transaction]

        let transactions = try await sut.execute(predicates: [.accountId("non-existent")])

        XCTAssertTrue(transactions.isEmpty)
    }

    // MARK: - Get Transactions by Date Range Tests

    func testExecuteForDateRangeReturnsOnlyTransactionsInRange() async throws {
        let calendar = Calendar.current
        let now = Date()

        let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!
        let today = now
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        let nextWeek = calendar.date(byAdding: .day, value: 7, to: now)!

        let oldTransaction = Transaction(
            id: "old",
            type: .expense,
            fromAmount: 10.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: yesterday
        )
        let currentTransaction1 = Transaction(
            id: "current1",
            type: .expense,
            fromAmount: 20.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: today
        )
        let currentTransaction2 = Transaction(
            id: "current2",
            type: .income,
            fromAmount: 0,
            toAmount: 100.0,
            fromAccountId: "",
            toAccountId: "account-1",
            date: tomorrow
        )
        let futureTransaction = Transaction(
            id: "future",
            type: .expense,
            fromAmount: 30.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: nextWeek
        )

        mockRepository.transactions = [oldTransaction, currentTransaction1, currentTransaction2, futureTransaction]

        let transactions = try await sut.execute(predicates: [.dateInRange(from: today, to: tomorrow)])

        XCTAssertEqual(transactions.count, 2)
        XCTAssertTrue(transactions.contains { $0.id == "current1" })
        XCTAssertTrue(transactions.contains { $0.id == "current2" })
        XCTAssertFalse(transactions.contains { $0.id == "old" })
        XCTAssertFalse(transactions.contains { $0.id == "future" })
    }

    func testExecuteForDateRangeReturnsEmptyForEmptyRange() async throws {
        let transaction = Transaction(
            id: "1",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )
        mockRepository.transactions = [transaction]

        let futureDate = Date()
        let pastDate = Date(timeIntervalSince1970: 0)

        let transactions = try await sut.execute(predicates: [.dateInRange(from: futureDate, to: pastDate)])

        XCTAssertTrue(transactions.isEmpty)
    }

    func testExecuteForDateRangeBoundaryConditions() async throws {
        let exactDate = Date()
        let transaction = Transaction(
            id: "exact",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: exactDate
        )
        mockRepository.transactions = [transaction]

        let transactions = try await sut.execute(predicates: [.dateInRange(from: exactDate, to: exactDate)])

        XCTAssertEqual(transactions.count, 1)
        XCTAssertEqual(transactions.first?.id, "exact")
    }

    // MARK: - Multiple Transaction Types

    func testExecuteReturnsAllTransactionTypes() async throws {
        let expense = Transaction(
            id: "expense",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )
        let income = Transaction(
            id: "income",
            type: .income,
            fromAmount: 0,
            toAmount: 100.0,
            fromAccountId: "",
            toAccountId: "account-1",
            date: Date()
        )
        let transfer = Transaction(
            id: "transfer",
            type: .transfer,
            fromAmount: 75.0,
            toAmount: 75.0,
            fromAccountId: "account-1",
            toAccountId: "account-2",
            date: Date()
        )
        mockRepository.transactions = [expense, income, transfer]

        let transactions = try await sut.execute(predicates: [])

        XCTAssertEqual(transactions.count, 3)
        XCTAssertTrue(transactions.contains { $0.type == .expense })
        XCTAssertTrue(transactions.contains { $0.type == .income })
        XCTAssertTrue(transactions.contains { $0.type == .transfer })
    }

    // MARK: - Predicate-Based Filtering Tests

    func testExecuteWithPredicatesFiltersCorrectly() async throws {
        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!.addingTimeInterval(-1)

        let expenseInRange = Transaction(
            id: "expense1",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: now
        )
        let incomeInRange = Transaction(
            id: "income1",
            type: .income,
            fromAmount: 0,
            toAmount: 100.0,
            fromAccountId: "",
            toAccountId: "account-1",
            date: now
        )
        let expenseOutOfRange = Transaction(
            id: "expense2",
            type: .expense,
            fromAmount: 25.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: calendar.date(byAdding: .day, value: -2, to: now)!
        )
        mockRepository.transactions = [expenseInRange, incomeInRange, expenseOutOfRange]

        let predicates: [TransactionPredicate] = [
            .dateInRange(from: startOfDay, to: endOfDay),
            .transactionType(.expense)
        ]
        let transactions = try await sut.execute(predicates: predicates)

        XCTAssertEqual(transactions.count, 1)
        XCTAssertEqual(transactions.first?.id, "expense1")
    }

    func testExecuteWithPredicatesEmptyPredicatesReturnsAll() async throws {
        let transaction = Transaction(
            id: "1",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )
        mockRepository.transactions = [transaction]

        let transactions = try await sut.execute(predicates: [])

        XCTAssertEqual(transactions.count, 1)
    }

    func testExecuteWithPredicatesCategoryId() async throws {
        let foodTransaction = Transaction(
            id: "1",
            type: .expense,
            fromAmount: 30.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            categoryId: "food",
            date: Date()
        )
        let transportTransaction = Transaction(
            id: "2",
            type: .expense,
            fromAmount: 20.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            categoryId: "transport",
            date: Date()
        )
        mockRepository.transactions = [foodTransaction, transportTransaction]

        let transactions = try await sut.execute(predicates: [.categoryId("food")])

        XCTAssertEqual(transactions.count, 1)
        XCTAssertEqual(transactions.first?.categoryId, "food")
    }

    // MARK: - Large Dataset Tests

    func testExecuteHandlesLargeNumberOfTransactions() async throws {
        var largeDataset: [Transaction] = []
        for i: Int in 0..<1000 {
            let type: TransactionType = i % 3 == 0 ? .expense : (i % 3 == 1 ? .income : .transfer)
            let transaction = Transaction(
                id: "transaction-\(i)",
                type: type,
                fromAmount: type == .income ? 0 : Amount(Decimal(i)),
                toAmount: type == .expense ? 0 : Amount(Decimal(i)),
                fromAccountId: type == .income ? "" : "account-1",
                toAccountId: type == .expense ? "" : "account-2",
                date: Date()
            )
            largeDataset.append(transaction)
        }
        mockRepository.transactions = largeDataset

        let transactions = try await sut.execute(predicates: [])

        XCTAssertEqual(transactions.count, 1000)
    }
}
