import CoreDomain
import GRDB
@testable import SQLiteStore
import XCTest

/// Keyset pages: stable across equal dates and inserts, complete days on request.
final class TransactionPagingTests: XCTestCase {
    // MARK: - Lifecycle

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = try LocalStore.inMemory()
    }

    // MARK: - Tests

    func testPagesThroughEqualDatesWithoutGapsOrRepeats() throws {
        let sameDate = (1...7).map { QueryFixture.make(id: "s\($0)", date: QueryFixture.base) }
        let others = (1...5).map { QueryFixture.make(id: "o\($0)", date: QueryFixture.base.addingTimeInterval(Double(-$0) * 60)) }
        try QueryFixture.insert(sameDate + others, into: store)

        let pages = try allPages(limit: 3)

        XCTAssertEqual(pages.flatMap { $0 }, QueryFixture.sorted(sameDate + others).map(\.id))
        XCTAssertEqual(pages.map(\.count), [3, 3, 3, 3])
    }

    func testInsertsBetweenPagesDontShiftLaterPages() throws {
        let rows = (0..<10).map { QueryFixture.make(id: "r\($0)", date: QueryFixture.base.addingTimeInterval(Double(-$0) * 3_600)) }
        try QueryFixture.insert(rows, into: store)
        let first = try page(after: nil, limit: 3)
        XCTAssertEqual(first.transactions.map(\.id), ["r0", "r1", "r2"])

        let newer = QueryFixture.make(id: "new", date: QueryFixture.base.addingTimeInterval(60))
        let older = QueryFixture.make(id: "old", date: QueryFixture.base.addingTimeInterval(-4.5 * 3_600))
        try QueryFixture.insert([newer, older], into: store)
        let second = try page(after: first.next, limit: 3)
        let rest = try page(after: second.next, limit: nil)

        XCTAssertEqual(second.transactions.map(\.id), ["r3", "r4", "old"])
        XCTAssertEqual(rest.transactions.map(\.id), ["r5", "r6", "r7", "r8", "r9"])
        XCTAssertNil(rest.next)
    }

    func testLastPageHasNoNextCursorEvenWhenItIsFull() throws {
        try QueryFixture.insert((0..<4).map { QueryFixture.make(id: "r\($0)", date: QueryFixture.base.addingTimeInterval(Double(-$0))) }, into: store)

        let only = try page(after: nil, limit: 4)

        XCTAssertEqual(only.transactions.count, 4)
        XCTAssertNil(only.next)
    }

    func testCompletingTheDayExtendsThePageToTheEndOfItsLastDay() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let dayA = calendar.startOfDay(for: QueryFixture.base).addingTimeInterval(20 * 3_600)
        let dayB = dayA.addingTimeInterval(-86_400)
        let dayC = dayB.addingTimeInterval(-86_400)
        let rowsA: [Transaction] = (0..<3).map { index in QueryFixture.make(id: "a\(index)", date: dayA.addingTimeInterval(Double(-index) * 60)) }
        let rowsB: [Transaction] = (0..<4).map { index in QueryFixture.make(id: "b\(index)", date: dayB.addingTimeInterval(Double(-index) * 3_600)) }
        let rowsC: [Transaction] = (0..<2).map { index in QueryFixture.make(id: "c\(index)", date: dayC.addingTimeInterval(Double(-index) * 60)) }
        let rows = rowsA + rowsB + rowsC
        try QueryFixture.insert(rows, into: store)

        let first = try store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(limit: 4, completingDayIn: calendar), in: db)
        }
        let second = try store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(after: first.next, limit: 4, completingDayIn: calendar), in: db)
        }

        XCTAssertEqual(first.transactions.map(\.id), ["a0", "a1", "a2", "b0", "b1", "b2", "b3"])
        XCTAssertEqual(first.next, TransactionCursor(rows[6]))
        XCTAssertEqual(second.transactions.map(\.id), ["c0", "c1"])
        XCTAssertNil(second.next)
    }

    func testPagesKeepTheirFilters() throws {
        let rows = (0..<6).map { index in
            QueryFixture.make(id: "r\(index)", type: index.isMultiple(of: 2) ? .expense : .income, date: QueryFixture.base.addingTimeInterval(Double(-index) * 60))
        }
        try QueryFixture.insert(rows, into: store)

        let first = try page(after: nil, limit: 2, predicates: [.transactionType(.expense)])
        let second = try page(after: first.next, limit: 2, predicates: [.transactionType(.expense)])

        XCTAssertEqual(first.transactions.map(\.id), ["r0", "r2"])
        XCTAssertEqual(second.transactions.map(\.id), ["r4"])
        XCTAssertNil(second.next)
    }

    // MARK: - Private Variables

    private var store: LocalStore!
}

// MARK: - Private Methods

private extension TransactionPagingTests {
    func page(
        after cursor: TransactionCursor?,
        limit: Int?,
        predicates: [TransactionPredicate] = []
    ) throws -> TransactionPage {
        try store.writer.read { db in
            try TransactionQueries.page(TransactionQuery(predicates: predicates, after: cursor, limit: limit), in: db)
        }
    }

    func allPages(limit: Int) throws -> [[String]] {
        var pages: [[String]] = []
        var cursor: TransactionCursor?
        repeat {
            let next = try page(after: cursor, limit: limit)
            pages.append(next.transactions.map(\.id))
            cursor = next.next
        } while cursor != nil
        return pages
    }
}
