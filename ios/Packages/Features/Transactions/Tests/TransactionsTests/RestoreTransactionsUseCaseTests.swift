import CoreDomain
import Transactions
import TransactionsApi
import XCTest

/// Undo saves deleted transactions again under new ids.
@MainActor
final class RestoreTransactionsUseCaseTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() {
        super.setUp()
        repository = MockTransactionRepository()
        sut = RestoreTransactionsUseCaseImpl(repository: repository)
    }

    override func tearDown() {
        sut = nil
        repository = nil
        super.tearDown()
    }

    func testExecute_createsEveryPartInOneBatch_underNewIds_inTheSameSplit() async throws {
        try await sut.execute([part("a", amount: 10), part("b", amount: 20)])

        XCTAssertEqual(repository.batchedOperations.count, 1)
        XCTAssertEqual(repository.transactions.map(\.fromAmount), [10, 20])
        XCTAssertEqual(repository.transactions.map(\.groupId), ["group", "group"])
        XCTAssertTrue(Set(repository.transactions.map(\.id)).isDisjoint(with: ["a", "b"]))
        XCTAssertEqual(Set(repository.transactions.map(\.id)).count, 2)
    }

    func testExecute_nothingToRestore_writesNothing() async throws {
        try await sut.execute([])

        XCTAssertTrue(repository.batchedOperations.isEmpty)
    }

    // MARK: - Private Variables

    private var repository: MockTransactionRepository!
    private var sut: RestoreTransactionsUseCaseImpl!
}

// MARK: - Private Methods

private extension RestoreTransactionsUseCaseTests {
    func part(
        _ id: String,
        amount: Amount
    ) -> Transaction {
        Transaction(id: id, type: .expense, fromAmount: amount, fromAccountId: "acc", groupId: "group")
    }
}
