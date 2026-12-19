import CoreDomain
import GRDB
@testable import SQLiteStore
import XCTest

/// Every record maps a domain value to a row and back without loss (dates at the document's
/// millisecond precision).
final class RecordTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try LocalStore.inMemory()
    }

    // MARK: - Tests

    func testTransactionRoundTrip() throws {
        let transaction = Transaction(
            id: "t1",
            type: .transfer,
            fromAmount: Amount(rawValue: 123_456),
            toAmount: Amount(rawValue: 98_765),
            fromAccountId: "a1",
            toAccountId: "a2",
            categoryId: "c1",
            description: "Rent",
            notes: "March",
            date: Constants.date,
            tags: ["home", "bills"],
            createdBy: "Ana",
            groupId: "g1",
            createdAt: Constants.date,
            updatedAt: Constants.date.addingTimeInterval(60)
        )
        try store.writer.write { db in try TransactionRecord.write(transaction, in: db) }

        let read = try store.writer.read { db in try TransactionRecord.fetchOne(db, key: "t1")?.toDomain() }
        XCTAssertEqual(read, transaction)
    }

    func testDatesKeepTheDocumentsMillisecondPrecision() throws {
        let precise = Date(timeIntervalSince1970: 1_790_000_000.123_789)
        let transaction = Transaction(type: .expense, fromAmount: 1, fromAccountId: "a1", date: precise, createdAt: precise, updatedAt: precise)
        try store.writer.write { db in try TransactionRecord.write(transaction, in: db) }

        let read = try store.writer.read { db in try TransactionRecord.fetchOne(db, key: transaction.id)?.toDomain() }
        XCTAssertEqual(read?.date, Date(timeIntervalSince1970: 1_790_000_000.123))
        XCTAssertEqual(StoredValue.milliseconds(precise), 1_790_000_000_123)
    }

    func testAccountRoundTripTakesTheBalanceFromTheCaller() throws {
        let account = Account(
            id: "a1", name: "Card", type: .creditCard, currencyCode: "EUR",
            initialBalance: Amount(rawValue: 50_000), transactionsBalance: Amount(rawValue: 7),
            isIncludedInTotal: false, icon: "card", color: "#112233",
            createdAt: Constants.date, updatedAt: Constants.date
        )
        try store.writer.write { db in try AccountRecord.from(account).insert(db) }

        let record = try store.writer.read { db in try AccountRecord.fetchOne(db, key: "a1") }
        XCTAssertEqual(record?.toDomain(transactionsBalance: Amount(rawValue: 7)), account)
        XCTAssertEqual(record?.toDomain().transactionsBalance, .zero)
    }

    func testCategoryRoundTrip() throws {
        let category = SpendingCategory(id: "c2", name: "Groceries", parentCategoryId: "c1", icon: "cart", type: .income)
        try store.writer.write { db in try CategoryRecord.from(category).insert(db) }

        let read = try store.writer.read { db in try CategoryRecord.fetchOne(db, key: "c2")?.toDomain() }
        XCTAssertEqual(read, category)
    }

    func testFavoriteRoundTripKeepsMissingAmountAndCategory() throws {
        let favorites = [
            Favorite(id: "f1", type: .expense, amount: Amount(rawValue: 25_000), accountId: "a1", categoryId: "c1", description: "Coffee", color: "#abc", tags: ["work"], order: 2, createdAt: Constants.date, updatedAt: Constants.date),
            Favorite(id: "f2", type: .transfer, amount: nil, accountId: "a1", toAccountId: "a2", categoryId: nil, createdAt: Constants.date, updatedAt: Constants.date)
        ]
        try store.writer.write { db in
            for favorite in favorites { try FavoriteRecord.from(favorite).insert(db) }
        }

        let read = try store.writer.read { db in try FavoriteRecord.order(FavoriteRecord.Columns.id).fetchAll(db).map { $0.toDomain() } }
        XCTAssertEqual(read, favorites)
    }

    func testLocalRecordsRoundTrip() throws {
        var transaction = Transaction(id: "d1", type: .income, fromAmount: 0, toAmount: 3, fromAccountId: "", toAccountId: "a1", date: Constants.date, tags: ["x"], createdAt: Constants.date, updatedAt: Constants.date)
        transaction.isDraft = true
        let draft = TransactionDraft(transaction: transaction, spokenText: "three euros", pendingInterpretation: Data([1, 2]), createdAt: Constants.date)
        try store.writer.write { db in
            try TagRecord(name: "trip", createdAt: 1).insert(db)
            try DraftRecord.from(draft).insert(db)
        }

        try store.writer.read { db in
            XCTAssertEqual(try TagRecord.fetchAll(db), [TagRecord(name: "trip", createdAt: 1)])
            XCTAssertEqual(try DraftRecord.fetchOne(db, key: "d1")?.toDomain(), draft)
        }
    }

    func testSearchTextFoldsCaseAndDiacriticsAndIncludesTagsAndAmounts() {
        let transaction = Transaction(
            type: .transfer,
            fromAmount: Amount(rawValue: 125_000),
            toAmount: Amount(rawValue: 14_000_000),
            fromAccountId: "a1",
            toAccountId: "a2",
            description: "Café ČOKOLADA",
            notes: "Für Ana",
            tags: ["Trip"]
        )

        XCTAssertEqual(TransactionSearchText.make(for: transaction), "cafe cokolada fur ana trip 12.5 1400")
    }

    func testBudgetLineRoundTrip() throws {
        let lines = [
            BudgetLine.income(amount: Amount(rawValue: 42_000_000), currencyCode: "USD"),
            BudgetLine.other(amount: Amount(rawValue: 3_000_000), currencyCode: "USD"),
            BudgetLine.category("c1", amount: Amount(rawValue: 5_000_123), currencyCode: "EUR")
        ]
        try store.writer.write { db in
            for line in lines {
                try BudgetLineRecord.from(line).insert(db)
            }
        }

        let read = try store.writer.read { db in try BudgetLineRecord.fetchLines(db) }

        XCTAssertEqual(read, lines.sorted { $0.id < $1.id })
    }

    func testBudgetLineWithUnknownKind_IsSkipped() throws {
        let line = BudgetLine.income(amount: Amount(rawValue: 1), currencyCode: "USD")
        try store.writer.write { db in
            try BudgetLineRecord.from(line).insert(db)
            var unknown = BudgetLineRecord.from(BudgetLine.other(amount: Amount(rawValue: 2), currencyCode: "USD"))
            unknown.kind = "yearly"
            try unknown.insert(db)
        }

        let read = try store.writer.read { db in try BudgetLineRecord.fetchLines(db) }

        XCTAssertEqual(read, [line])
    }

    func testStringListsAreJSONArrays() {
        XCTAssertEqual(StoredValue.json([]), "[]")
        XCTAssertEqual(StoredValue.list(json: StoredValue.json(["a \"b\"", "ć"])), ["a \"b\"", "ć"])
        XCTAssertEqual(StoredValue.list(json: "not json"), [])
    }

    // MARK: - Private Variables

    private var store: LocalStore!

    // MARK: - Constants

    private enum Constants {
        static let date = Date(timeIntervalSince1970: 1_790_000_000.25)
    }
}
