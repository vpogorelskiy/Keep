import CoreDomain
import GRDB
@testable import SQLiteStore
import XCTest

/// Every `TransactionPredicate` evaluated in SQL returns exactly what `matches(_:)` returns in
/// memory, in the store's order. No account or category rows are stored here, so `.text` can't
/// match names and both sides see the same thing.
final class TransactionFilterParityTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try LocalStore.inMemory()
        try QueryFixture.insert(QueryFixture.transactions, into: store)
    }

    // MARK: - Tests

    func testEachPredicateMatchesTheInMemoryFilter() throws {
        let from = QueryFixture.base.addingTimeInterval(-30 * 86_400)
        let to = QueryFixture.base.addingTimeInterval(-5 * 86_400)
        let cases: [[TransactionPredicate]] = [
            [],
            [.transactionId("t005")],
            [.transactionId("missing")],
            [.dateInRange(from: from, to: to)],
            [.accountId("a1")],
            [.categoryId("c1")],
            [.categoryIdIn(["c1", "i0"])],
            [.categoryIdIn([])],
            [.transactionType(.income)],
            [.transactionTypes([.income, .transfer])],
            [.transactionTypes([])],
            [.isDraft(true)],
            [.isDraft(false)],
            [.groupId("t011-group")],
            [.groupId("missing")],
            [.tagContains("trip")],
            [.tagContains("kids")],
            [.tagContains("tri")],
            [.groupId("t033-group"), .tagContains("trip")],
            [.amountRange(min: Amount(100), max: nil)],
            [.amountRange(min: nil, max: Amount(50))],
            [.amountRange(min: Amount(10), max: Amount(200))],
            [.amountRange(min: nil, max: nil)]
        ]
        for predicates in cases {
            try assertParity(predicates)
        }
    }

    func testKeywordSearchMatchesTheInMemoryFilter() throws {
        let queries = [
            "cafe", "CAFÉ", "café grand", "co", "c", "50%", "off_", "\"flat\"", "flat\"", "straße", "unicode",
            "note 1", "12", "kids", "  ", "", "%", "_", "no such text"
        ]
        for query in queries {
            try assertParity([.text(query)])
        }
    }

    func testCombinedPredicatesMatchTheInMemoryFilter() throws {
        let from = QueryFixture.base.addingTimeInterval(-60 * 86_400)
        try assertParity([.accountId("a0"), .transactionType(.expense), .text("cafe")])
        try assertParity([.dateInRange(from: from, to: QueryFixture.base), .categoryIdIn(["c0", "c2", "i1"]), .tagContains("trip"), .amountRange(min: Amount(20), max: nil)])
        try assertParity([.isDraft(false), .transactionTypes([.expense, .income]), .text("co")])
    }

    // MARK: - Private Variables

    private var store: LocalStore!
}

// MARK: - Private Methods

private extension TransactionFilterParityTests {
    func assertParity(
        _ predicates: [TransactionPredicate],
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let expected = QueryFixture.sorted(QueryFixture.transactions.filter { transaction in
            predicates.allSatisfy { $0.matches(transaction) }
        })
        let actual = try store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(predicates: predicates), in: db).transactions
        }
        XCTAssertEqual(actual.map(\.id), expected.map(\.id), "\(predicates)", file: file, line: line)
        let count = try store.writer.read { db in try TransactionQueries.count(predicates, in: db) }
        XCTAssertEqual(count, expected.count, "count of \(predicates)", file: file, line: line)
    }
}
