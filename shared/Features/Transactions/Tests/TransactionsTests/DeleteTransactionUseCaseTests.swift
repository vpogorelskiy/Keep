import CoreDomain
import Transactions
import TransactionsApi
import XCTest

/// Deleting a split deletes every part that shares its `groupId` (ADR 0067).
@MainActor
final class DeleteTransactionUseCaseTests: XCTestCase {
    // MARK: - Public Methods

    override func setUp() {
        super.setUp()
        repository = MockTransactionRepository()
        sut = DeleteTransactionUseCaseImpl(repository: repository)
    }

    override func tearDown() {
        sut = nil
        repository = nil
        super.tearDown()
    }

    func testExecuteGroupId_deletesEveryPartInOneBatch_andNothingElse() async throws {
        repository.transactions = [part("a", groupId: "group"), part("b", groupId: "group"), part("other", groupId: "other"), part("plain", groupId: nil)]

        try await sut.execute(groupId: "group")

        XCTAssertEqual(repository.batchedOperations.count, 1)
        let deletedIds: [String] = (repository.batchedOperations.first ?? []).compactMap { operation in
            if case .delete(let id) = operation { return id } else { return nil }
        }
        XCTAssertEqual(deletedIds, ["a", "b"])
        XCTAssertEqual(repository.batchedOperations.first?.count, 2, "deletes only")
        XCTAssertEqual(Set(repository.transactions.map(\.id)), ["other", "plain"])
    }

    func testExecuteGroupId_noPartsLeft_writesNothing() async throws {
        try await sut.execute(groupId: "gone")

        XCTAssertTrue(repository.batchedOperations.isEmpty)
    }

    func testExecuteGroupId_batchFails_throws() async throws {
        repository.transactions = [part("a", groupId: "group")]
        repository.batchError = TestError.failed

        do {
            try await sut.execute(groupId: "group")
            XCTFail("expected the delete to fail")
        } catch {
            XCTAssertEqual(error as? TestError, .failed)
        }
    }

    func testExecuteId_deletesOnlyThatTransaction() async throws {
        repository.transactions = [part("a", groupId: "group"), part("b", groupId: "group")]

        try await sut.execute(id: "a")

        XCTAssertEqual(repository.deletedIds, ["a"])
        XCTAssertEqual(repository.transactions.map(\.id), ["b"])
    }

    // MARK: - Private Variables

    private var repository: MockTransactionRepository!
    private var sut: DeleteTransactionUseCaseImpl!
}

// MARK: - Private Methods

private extension DeleteTransactionUseCaseTests {
    enum TestError: Error {
        case failed
    }

    func part(
        _ id: String,
        groupId: String?
    ) -> Transaction {
        Transaction(id: id, type: .expense, fromAmount: 10, fromAccountId: "acc", groupId: groupId)
    }
}
