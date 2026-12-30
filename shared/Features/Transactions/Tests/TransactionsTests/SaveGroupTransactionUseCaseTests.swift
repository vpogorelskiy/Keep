import CoreDomain
import Transactions
import TransactionsApi
import XCTest

/// A split is saved as its parts sharing a `groupId`; there is no parent record (ADR 0067).
@MainActor
final class SaveGroupTransactionUseCaseTests: XCTestCase {
    // MARK: - Create flow

    func testExecute_create_createsOnlyThePartsInOneBatch_allWithTheGroupId() async throws {
        let first = part("c1", amount: 30, groupId: nil)
        let second = part("c2", amount: 20, groupId: "stale-group")

        try await sut.execute(groupId: "group-1", parts: [first, second], isEditing: false)

        XCTAssertEqual(repository.batchedOperations.count, 1)
        let batch = try XCTUnwrap(repository.batchedOperations.first)
        let created: [Transaction] = batch.compactMap { op in
            if case .create(let transaction) = op { return transaction } else { return nil }
        }
        XCTAssertEqual(created.map(\.id), ["c1", "c2"], "no record for the split itself")
        XCTAssertEqual(batch.count, 2)
        XCTAssertEqual(created.map(\.groupId), ["group-1", "group-1"], "every part gets the split's groupId")
    }

    // MARK: - Edit flow

    func testExecute_edit_keepsTheGroupId_updatesKeptParts_deletesRemoved_createsNew() async throws {
        repository.transactions = [part("stale", amount: 10, groupId: "group-1"), part("kept", amount: 20, groupId: "group-1")]

        try await sut.execute(
            groupId: "group-1",
            parts: [part("kept", amount: 25, groupId: "group-1"), part("new", amount: 10, groupId: nil)],
            isEditing: true
        )

        XCTAssertEqual(repository.batchedOperations.count, 1, "one atomic batch")
        let batch = try XCTUnwrap(repository.batchedOperations.first)
        let deletedIds: [String] = batch.compactMap { op in
            if case .delete(let id) = op { return id } else { return nil }
        }
        let updated: [Transaction] = batch.compactMap { op in
            if case .update(let transaction) = op { return transaction } else { return nil }
        }
        let created: [Transaction] = batch.compactMap { op in
            if case .create(let transaction) = op { return transaction } else { return nil }
        }
        XCTAssertEqual(deletedIds, ["stale"], "Only the removed part is deleted")
        XCTAssertEqual(updated.map(\.id), ["kept"], "A part with a stored id updates in place")
        XCTAssertEqual(updated.first?.fromAmount, 25)
        XCTAssertEqual(created.map(\.id), ["new"])
        XCTAssertEqual((updated + created).map(\.groupId), ["group-1", "group-1"])
        XCTAssertEqual(Set(repository.transactions.map(\.id)), ["kept", "new"])
    }

    /// An edited plain transaction that became a split keeps its id for the first part: it is updated,
    /// not created again next to the old row.
    func testExecute_whenBatchFails_surfacesError() async {
        struct Boom: Error {}
        repository.batchError = Boom()

        do {
            try await sut.execute(groupId: "group-1", parts: [part("c1", amount: 10, groupId: nil)], isEditing: false)
            XCTFail("Expected error to propagate")
        } catch {
            XCTAssertTrue(error is Boom)
        }
    }

    // MARK: - Validation

    func testExecute_validatesParts_rejectsEmptyAccountId() async {
        var noAccount = part("c1", amount: 10, groupId: nil)
        noAccount.fromAccountId = ""

        do {
            try await sut.execute(groupId: "group-1", parts: [noAccount], isEditing: false)
            XCTFail("Expected TransactionError.invalidAccount")
        } catch let error as TransactionError {
            XCTAssertEqual(error, .invalidAccount)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        XCTAssertTrue(repository.batchedOperations.isEmpty)
    }

    func testExecute_validatesParts_rejectsZeroAmountPart() async {
        do {
            try await sut.execute(groupId: "group-1", parts: [part("c1", amount: 0, groupId: nil)], isEditing: false)
            XCTFail("Expected TransactionError.invalidAmount")
        } catch let error as TransactionError {
            XCTAssertEqual(error, .invalidAmount)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        XCTAssertTrue(repository.batchedOperations.isEmpty)
    }

    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        repository = MockTransactionRepository()
        sut = SaveGroupTransactionUseCaseImpl(repository: repository)
    }

    override func tearDown() {
        sut = nil
        repository = nil
        super.tearDown()
    }

    // MARK: - Private Variables

    private var repository: MockTransactionRepository!
    private var sut: SaveGroupTransactionUseCaseImpl!
}

// MARK: - Private Methods

private extension SaveGroupTransactionUseCaseTests {
    func part(
        _ id: String,
        amount: Amount,
        groupId: String?
    ) -> Transaction {
        Transaction(id: id, type: .expense, fromAmount: amount, fromAccountId: "acc1", categoryId: "food", groupId: groupId)
    }
}

extension TransactionError: Equatable {
    public static func == (lhs: TransactionError, rhs: TransactionError) -> Bool {
        switch (lhs, rhs) {
        case (.invalidAmount, .invalidAmount),
             (.invalidAccount, .invalidAccount),
             (.invalidDestinationAccount, .invalidDestinationAccount):
            return true
        default:
            return false
        }
    }
}
