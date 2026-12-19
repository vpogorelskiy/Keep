import XCTest
import CoreDomain
import TransactionsApi
@testable import Transactions

final class CreateTransactionUseCaseTests: XCTestCase {
    var sut: CreateTransactionUseCaseImpl!
    var mockRepository: MockTransactionRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockTransactionRepository()
        sut = CreateTransactionUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteCreatesExpenseTransaction() async throws {
        // Given
        let transaction = Transaction(
            id: "expense-1",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            description: "Groceries",
            date: Date()
        )

        // When
        try await sut.execute(transaction: transaction)

        // Then
        XCTAssertEqual(mockRepository.createdTransactions.count, 1)
        XCTAssertEqual(mockRepository.createdTransactions.first?.id, "expense-1")
        XCTAssertEqual(mockRepository.createdTransactions.first?.type, .expense)
        XCTAssertEqual(mockRepository.createdTransactions.first?.fromAmount, 50.0)
    }

    func testExecuteCreatesIncomeTransaction() async throws {
        // Given
        let transaction = Transaction(
            id: "income-1",
            type: .income,
            fromAmount: 0,
            toAmount: 1000.0,
            fromAccountId: "",
            toAccountId: "account-1",
            description: "Salary",
            date: Date()
        )

        // When
        try await sut.execute(transaction: transaction)

        // Then
        XCTAssertEqual(mockRepository.createdTransactions.count, 1)
        XCTAssertEqual(mockRepository.createdTransactions.first?.type, .income)
    }

    func testExecuteCreatesTransferTransaction() async throws {
        // Given
        let transaction = Transaction(
            id: "transfer-1",
            type: .transfer,
            fromAmount: 200.0,
            toAmount: 200.0,
            fromAccountId: "account-1",
            toAccountId: "account-2",
            description: "Transfer",
            date: Date()
        )

        // When
        try await sut.execute(transaction: transaction)

        // Then
        XCTAssertEqual(mockRepository.createdTransactions.count, 1)
        XCTAssertEqual(mockRepository.createdTransactions.first?.type, .transfer)
        XCTAssertEqual(mockRepository.createdTransactions.first?.toAccountId, "account-2")
        XCTAssertEqual(mockRepository.createdTransactions.first?.fromAmount, 200.0)
    }

    // MARK: - Validation Tests

    func testExecuteAcceptsPositiveAmounts() async throws {
        // Given
        let transaction = Transaction(
            id: "valid-1",
            type: .income,
            fromAmount: 0,
            toAmount: 50.0,
            fromAccountId: "",
            toAccountId: "account-1",
            date: Date()
        )

        // When/Then - should not throw
        try await sut.execute(transaction: transaction)
        XCTAssertEqual(mockRepository.createdTransactions.count, 1)
    }

    func testExecuteAcceptsExpenseWithPositiveFromAmount() async throws {
        let transaction = Transaction(
            id: "valid-2",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )

        try await sut.execute(transaction: transaction)
        XCTAssertEqual(mockRepository.createdTransactions.count, 1)
    }

    func testExecuteThrowsErrorForZeroAmount() async {
        // Given
        let transaction = Transaction(
            id: "invalid-2",
            type: .expense,
            fromAmount: 0.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )

        // When/Then
        do {
            try await sut.execute(transaction: transaction)
            XCTFail("Expected error to be thrown for zero amount")
        } catch let error as TransactionError {
            XCTAssertEqual(error, .invalidAmount)
        } catch {
            XCTFail("Expected TransactionError.invalidAmount, got \(error)")
        }
    }

    func testExecuteThrowsErrorForEmptyAccountId() async {
        // Given
        let transaction = Transaction(
            id: "invalid-3",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "",
            toAccountId: "",
            date: Date()
        )

        // When/Then
        do {
            try await sut.execute(transaction: transaction)
            XCTFail("Expected error to be thrown for empty account ID")
        } catch let error as TransactionError {
            XCTAssertEqual(error, .invalidAccount)
        } catch {
            XCTFail("Expected TransactionError.invalidAccount, got \(error)")
        }
    }

    func testExecuteThrowsErrorForTransferWithEmptyDestination() async {
        // Given
        let transaction = Transaction(
            id: "invalid-4",
            type: .transfer,
            fromAmount: 100.0,
            toAmount: 100.0,
            fromAccountId: "account-1",
            toAccountId: "",
            date: Date()
        )

        // When/Then
        do {
            try await sut.execute(transaction: transaction)
            XCTFail("Expected error to be thrown for transfer without destination")
        } catch let error as TransactionError {
            XCTAssertEqual(error, .invalidDestinationAccount)
        } catch {
            XCTFail("Expected TransactionError.invalidDestinationAccount, got \(error)")
        }
    }

    func testExecuteThrowsErrorForTransferWithSameSourceAndDestination() async {
        // Given
        let transaction = Transaction(
            id: "invalid-5",
            type: .transfer,
            fromAmount: 100.0,
            toAmount: 100.0,
            fromAccountId: "account-1",
            toAccountId: "account-1",
            date: Date()
        )

        // When/Then
        do {
            try await sut.execute(transaction: transaction)
            XCTFail("Expected error to be thrown for transfer with same source and destination")
        } catch let error as TransactionError {
            XCTAssertEqual(error, .invalidDestinationAccount)
        } catch {
            XCTFail("Expected TransactionError.invalidDestinationAccount, got \(error)")
        }
    }

    // MARK: - Edge Cases

    func testExecuteWithOptionalFields() async throws {
        // Given
        let transaction = Transaction(
            id: "optional-fields",
            type: .expense,
            fromAmount: 50.0,
            toAmount: 0,
            fromAccountId: "account-1",
            toAccountId: "",
            categoryId: "food",
            description: "Lunch",
            notes: "With client",
            date: Date(),
            tags: ["work", "meal"]
        )

        // When
        try await sut.execute(transaction: transaction)

        // Then
        let created = mockRepository.createdTransactions.first
        XCTAssertEqual(created?.categoryId, "food")
        XCTAssertEqual(created?.notes, "With client")
        XCTAssertEqual(created?.tags, ["work", "meal"])
    }

    func testExecuteWithLargeAmount() async throws {
        // Given
        let transaction = Transaction(
            id: "large-amount",
            type: .income,
            fromAmount: 0,
            toAmount: 999999999.99,
            fromAccountId: "",
            toAccountId: "account-1",
            date: Date()
        )

        // When
        try await sut.execute(transaction: transaction)

        // Then
        XCTAssertEqual(mockRepository.createdTransactions.first?.toAmount, 999999999.99)
    }
}
