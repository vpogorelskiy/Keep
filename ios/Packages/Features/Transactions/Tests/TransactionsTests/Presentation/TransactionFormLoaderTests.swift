import CoreDomain
import FactoryKit
import XCTest
@testable import Transactions

/// What the Add Transaction sheet opens on, and which form it needs.
@MainActor
final class TransactionFormLoaderTests: XCTestCase {
    // MARK: - Public Variables

    var getTransactions: MockGetTransactionsUseCase!
    var drafts: MockDraftStore!

    // MARK: - Public Methods

    override func setUp() async throws {
        getTransactions = MockGetTransactionsUseCase()
        drafts = StubFormDeps.registerContainer(getTransactions: getTransactions)
    }

    override func tearDown() async throws {
        Container.shared.reset()
        getTransactions = nil
        drafts = nil
    }

    func testNewTransaction_LoadsNothing() async throws {
        let loaded = try await TransactionFormLoader().load(.create())

        XCTAssertNil(loaded)
    }

    func testEdit_PlainTransaction_NeedsThePlainForm() async throws {
        getTransactions.transactionsToReturn = [Transaction(id: "tx", type: .expense, fromAmount: 5, fromAccountId: "cash")]

        let loaded = try await TransactionFormLoader().load(.edit(transactionId: "tx"))

        guard case .plain(let transaction) = loaded?.source else { return XCTFail("Expected the plain form") }
        XCTAssertEqual(transaction.id, "tx")
    }

    func testEdit_SplitByItsGroupId_NeedsTheSplitForm() async throws {
        getTransactions.transactionsToReturn = savedSplit()

        let loaded = try await TransactionFormLoader().load(.edit(transactionId: "group"))

        guard case let .split(merged, breakdown) = loaded?.source else { return XCTFail("Expected the split form") }
        XCTAssertEqual(merged.id, "group")
        XCTAssertEqual(merged.groupId, "group")
        XCTAssertEqual(breakdown.total, 30, "the sum of the parts")
        XCTAssertEqual(breakdown.parts.map(\.id), ["a", "b"], "oldest part first")
        XCTAssertEqual(breakdown.parts.map(\.amount), [10, 20])
        XCTAssertEqual(merged.fromAccountId, "cash")
        XCTAssertEqual(merged.type, .expense)
    }

    /// A part opened on its own (the category drill-down passes the group id, older links a part id)
    /// opens the whole split.
    func testEdit_SplitByAPartsId_OpensTheWholeSplit() async throws {
        getTransactions.transactionsToReturn = savedSplit()

        let loaded = try await TransactionFormLoader().load(.edit(transactionId: "b"))

        guard case let .split(merged, breakdown) = loaded?.source else { return XCTFail("Expected the split form") }
        XCTAssertEqual(merged.id, "group")
        XCTAssertEqual(breakdown.parts.map(\.id), ["a", "b"])
    }

    /// Parts that disagree after concurrent edits on two devices: the form shows the longest
    /// description and note, and every tag any part has.
    func testEdit_SplitWithDisagreeingParts_ShowsTheLongestTextsAndEveryTag() async throws {
        getTransactions.transactionsToReturn = savedSplit()

        let loaded = try await TransactionFormLoader().load(.edit(transactionId: "group"))

        guard case let .split(merged, _) = loaded?.source else { return XCTFail("Expected the split form") }
        XCTAssertEqual(merged.description, "Weekly shopping")
        XCTAssertEqual(merged.notes, "Paid with the old card")
        XCTAssertEqual(merged.tags, ["home", "trip"])
    }

    func testEdit_NothingWithThatId_LoadsNothing() async throws {
        getTransactions.transactionsToReturn = savedSplit()

        let loaded = try await TransactionFormLoader().load(.edit(transactionId: "gone"))

        XCTAssertNil(loaded, "the sheet closes with the couldn't-open message")
    }

    func testEdit_ReadFails_Throws() async {
        struct Boom: Error {}
        getTransactions.error = Boom()

        do {
            _ = try await TransactionFormLoader().load(.edit(transactionId: "group"))
            XCTFail("A failed read must not open an empty form")
        } catch {
            XCTAssertTrue(error is Boom)
        }
    }

    func testCopy_SplitRow_IsCopiedAsOnePlainTransactionOfTheTotal() async throws {
        getTransactions.transactionsToReturn = savedSplit()

        let loaded = try await TransactionFormLoader().load(.copy(transactionId: "group"))

        guard case .plain(let transaction) = loaded?.source else { return XCTFail("Expected the plain form") }
        XCTAssertEqual(transaction.fromAmount, 30)
        XCTAssertNil(transaction.categoryId)
        XCTAssertEqual(transaction.description, "Weekly shopping")
    }

    func testCopy_Part_IsCopiedAsThatPart() async throws {
        getTransactions.transactionsToReturn = savedSplit()

        let loaded = try await TransactionFormLoader().load(.copy(transactionId: "a"))

        guard case .plain(let transaction) = loaded?.source else { return XCTFail("Expected the plain form") }
        XCTAssertEqual(transaction.id, "a")
        XCTAssertEqual(transaction.fromAmount, 10)
    }

    func testDraft_CarriesItsApplePayCardAndMerchant() async throws {
        drafts.drafts = [Transaction(id: "draft", type: .expense, fromAmount: 5, fromAccountId: "cash", isDraft: true)]
        drafts.walletCards = ["draft": "Visa"]
        drafts.walletMerchants = ["draft": "Lidl"]

        let loaded = try await TransactionFormLoader().load(.editDraft(draftId: "draft"))

        XCTAssertEqual(loaded?.walletCard, "Visa")
        XCTAssertEqual(loaded?.walletMerchant, "Lidl")
    }

    func testDraft_AlreadyGone_Fails() async {
        do {
            _ = try await TransactionFormLoader().load(.editDraft(draftId: "gone"))
            XCTFail("A missing draft must not open an empty form")
        } catch TransactionFormLoader.LoadError.draftNotFound {
            // Expected: the sheet closes with a toast.
        } catch {
            XCTFail("Unexpected error \(error)")
        }
    }
}

// MARK: - Private Methods

private extension TransactionFormLoaderTests {
    /// Two parts of the split "group" that disagree on description, note and tags.
    func savedSplit() -> [Transaction] {
        [
            Transaction(
                id: "a", type: .expense, fromAmount: 10, fromAccountId: "cash", categoryId: "food",
                description: "Shopping", notes: "Paid with the old card", tags: ["home"], groupId: "group",
                createdAt: Date(timeIntervalSince1970: 1)
            ),
            Transaction(
                id: "b", type: .expense, fromAmount: 20, fromAccountId: "cash", categoryId: "home",
                description: "Weekly shopping", notes: "Card", tags: ["trip", "home"], groupId: "group",
                createdAt: Date(timeIntervalSince1970: 2)
            )
        ]
    }
}
