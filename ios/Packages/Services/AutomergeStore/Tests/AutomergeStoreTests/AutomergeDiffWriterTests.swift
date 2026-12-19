import Automerge
@testable import AutomergeStore
import CoreDomain
import StorageApi
import XCTest

final class AutomergeDiffWriterTests: XCTestCase {
    let sut = AutomergeDiffWriter()
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    func testWrite_NewEntity_DecodesBack() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let transaction = makeTransaction(notes: "lunch", tags: ["food"])

        XCTAssertTrue(try sut.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document))

        XCTAssertEqual(try decode(transaction.id, from: document), transaction)
    }

    func testWrite_UnchangedEntity_ReportsNoChangeAndAddsNoOperations() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let transaction = makeTransaction(notes: "lunch", tags: ["food"])
        try sut.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)
        let heads = document.heads()

        XCTAssertFalse(try sut.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document))
        XCTAssertEqual(document.heads(), heads)
    }

    func testWrite_ClearedOptional_RemovesKey() throws {
        let document = DocumentSchema.makeEmptyDocument()
        var transaction = makeTransaction(notes: "lunch")
        try sut.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)

        transaction.notes = nil
        try sut.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)

        XCTAssertNil(try decode(transaction.id, from: document).notes)
    }

    func testConcurrentEditsOfDifferentFields_BothSurviveMerge() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let original = makeTransaction(notes: "lunch")
        try sut.write(original, collection: DocumentCollection.transaction.rawValue, id: original.id, into: base)

        let deviceA = base.fork()
        let deviceB = base.fork()
        var editedByA = original
        editedByA.fromAmount = 99
        var editedByB = original
        editedByB.notes = "dinner"
        try sut.write(editedByA, collection: DocumentCollection.transaction.rawValue, id: original.id, into: deviceA)
        try sut.write(editedByB, collection: DocumentCollection.transaction.rawValue, id: original.id, into: deviceB)

        try deviceA.merge(other: deviceB)

        let merged = try decode(original.id, from: deviceA)
        XCTAssertEqual(merged.fromAmount, 99)
        XCTAssertEqual(merged.notes, "dinner")
    }

    func testConcurrentRoutingEdits_MergeKeepsOneDevicesRoutingWhole() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let original = makeTransaction()
        try write(original, into: base)

        let deviceA = base.fork()
        let deviceB = base.fork()
        var transferByA = original
        transferByA.type = .transfer
        transferByA.toAccountId = "bank"
        transferByA.toAmount = 10
        var expenseByB = original
        expenseByB.fromAccountId = "card"
        expenseByB.fromAmount = 25
        try write(transferByA, into: deviceA)
        try write(expenseByB, into: deviceB)

        try deviceA.merge(other: deviceB)
        try deviceB.merge(other: deviceA)

        let merged = try decode(original.id, from: deviceA)
        let routing = Routing(merged)
        XCTAssertTrue(routing == Routing(transferByA) || routing == Routing(expenseByB), "mixed routing: \(routing)")
        XCTAssertEqual(Routing(try decode(original.id, from: deviceB)), routing, "both devices converge")
    }

    func testConcurrentRoutingAndNotesEdits_BothSurviveMerge() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let original = makeTransaction(notes: "lunch")
        try write(original, into: base)

        let deviceA = base.fork()
        let deviceB = base.fork()
        var editedByA = original
        editedByA.fromAmount = 99
        var editedByB = original
        editedByB.notes = "dinner"
        try write(editedByA, into: deviceA)
        try write(editedByB, into: deviceB)

        try deviceA.merge(other: deviceB)

        let merged = try decode(original.id, from: deviceA)
        XCTAssertEqual(merged.fromAmount, 99)
        XCTAssertEqual(merged.notes, "dinner")
    }

    func testConcurrentTagAddAndRemove_BothApplied() throws {
        let base = DocumentSchema.makeEmptyDocument()
        let original = makeTransaction(tags: ["food", "work"])
        try write(original, into: base)

        let deviceA = base.fork()
        let deviceB = base.fork()
        var editedByA = original
        editedByA.tags = ["food", "work", "team"]
        var editedByB = original
        editedByB.tags = ["food"]
        try write(editedByA, into: deviceA)
        try write(editedByB, into: deviceB)

        try deviceA.merge(other: deviceB)

        XCTAssertEqual(try decode(original.id, from: deviceA).tags, ["food", "team"])
    }

    func testTags_DuplicatesCollapseAndReadBackSorted() throws {
        let document = DocumentSchema.makeEmptyDocument()

        try write(makeTransaction(tags: ["work", "food", "work"]), into: document)

        XCTAssertEqual(try decode("tx-1", from: document).tags, ["food", "work"])
    }

    func testDerivedFields_AreNotStoredAndReadBackAsPlaceholders() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let account = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD", initialBalance: 5, transactionsBalance: 42)

        try sut.write(account, collection: DocumentCollection.account.rawValue, id: account.id, into: document)

        XCTAssertNil(try storedValue("transactionsBalance", collection: DocumentCollection.account.rawValue, id: account.id, in: document))
        let readAccount = try XCTUnwrap(
            AutomergeEntityReader().read(Account.self, collection: DocumentCollection.account.rawValue, from: document).first
        ).result.get()
        XCTAssertEqual(readAccount.transactionsBalance, 0)
        XCTAssertEqual(readAccount.initialBalance, 5)
    }

    /// A split is its parts (ADR 0067): the shared `groupId` is a plain string field of each part.
    func testSplitPart_StoresGroupIdAsAPlainField() throws {
        let document = DocumentSchema.makeEmptyDocument()
        var part = makeTransaction()
        part.groupId = "group-1"

        try write(part, into: document)

        XCTAssertEqual(
            try storedValue("groupId", collection: DocumentCollection.transaction.rawValue, id: part.id, in: document),
            .Scalar(.String("group-1"))
        )
        XCTAssertEqual(try decode(part.id, from: document).groupId, "group-1")
    }

    func testAmounts_AreStoredAsIntegerScalars() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let account = Account(id: "cash", name: "Cash", type: .cash, currencyCode: "USD", initialBalance: 12.5)

        try sut.write(account, collection: DocumentCollection.account.rawValue, id: account.id, into: document)

        XCTAssertEqual(
            try storedValue("initialBalance", collection: DocumentCollection.account.rawValue, id: account.id, in: document),
            .Scalar(.Int(125_000))
        )
    }

    func testCategoryPlacement_RoundTrips() throws {
        let document = DocumentSchema.makeEmptyDocument()
        let category = SpendingCategory(id: "sub", name: "Coffee", parentCategoryId: "food", type: .expense)

        try sut.write(category, collection: DocumentCollection.spendingCategory.rawValue, id: category.id, into: document)

        let read = try AutomergeEntityReader().read(SpendingCategory.self, collection: DocumentCollection.spendingCategory.rawValue, from: document)
        let decoded = try XCTUnwrap(read.first).result.get()
        XCTAssertEqual(decoded.parentCategoryId, "food")
        XCTAssertEqual(decoded.type, .expense)
    }
}

private struct Routing: Equatable {
    let type: TransactionType
    let fromAmount: Amount
    let toAmount: Amount
    let fromAccountId: String
    let toAccountId: String

    init(_ transaction: Transaction) {
        type = transaction.type
        fromAmount = transaction.fromAmount
        toAmount = transaction.toAmount
        fromAccountId = transaction.fromAccountId
        toAccountId = transaction.toAccountId
    }
}

// MARK: - Helpers

private extension AutomergeDiffWriterTests {
    func makeTransaction(notes: String? = nil, tags: [String] = []) -> Transaction {
        Transaction(
            id: "tx-1",
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            categoryId: "food",
            notes: notes,
            date: date,
            tags: tags,
            createdAt: date,
            updatedAt: date
        )
    }

    func decode(_ id: String, from document: Document) throws -> Transaction {
        let results = try AutomergeEntityReader().read(Transaction.self, collection: DocumentCollection.transaction.rawValue, ids: [id], from: document)
        return try XCTUnwrap(results.first).result.get()
    }

    func storedValue(_ key: String, collection: String, id: String, in document: Document) throws -> Value? {
        guard case .Object(let collectionId, .Map) = try document.get(obj: .ROOT, key: collection),
              case .Object(let entityId, .Map) = try document.get(obj: collectionId, key: id) else {
            return nil
        }
        return try document.get(obj: entityId, key: key)
    }

    func write(_ transaction: Transaction, into document: Document) throws {
        try sut.write(transaction, collection: DocumentCollection.transaction.rawValue, id: transaction.id, into: document)
    }
}
