import CoreDomain
import XCTest
@testable import Transactions

final class SplitRowMergerTests: XCTestCase {
    // MARK: - Public Variables

    var calendar: Calendar!

    // MARK: - Public Methods

    override func setUp() {
        super.setUp()
        calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
    }

    override func tearDown() {
        calendar = nil
        super.tearDown()
    }

    func testPlainTransactions_StayRowsOfTheirOwn() {
        let items = SplitRowMerger.items([plain("x"), plain("y")], completeCounts: nil, calendar: calendar)

        XCTAssertEqual(items.map(\.transaction.id), ["x", "y"])
        XCTAssertFalse(items.contains(where: \.isSplit))
    }

    func testPartsOfOneSplit_BecomeOneRowAtTheFirstPartsPosition() {
        let items = SplitRowMerger.items(
            [part("a", createdAt: 1), plain("x"), part("b", createdAt: 2)],
            completeCounts: nil,
            calendar: calendar
        )

        XCTAssertEqual(items.map(\.transaction.id), ["g", "x"])
        XCTAssertEqual(items.first?.isSplit, true)
        XCTAssertEqual(items.first?.transaction.fromAmount, Amount(rawValue: 20_000))
    }

    func testPartsOnDifferentDaysOrAccounts_BecomeSeparateRowsWithUniqueIds() {
        let items = SplitRowMerger.items(
            [
                part("a", createdAt: 1),
                part("b", createdAt: 2, date: Date(timeIntervalSince1970: 3 * 86_400)),
                part("c", createdAt: 3, account: "other")
            ],
            completeCounts: nil,
            calendar: calendar
        )

        XCTAssertEqual(items.map(\.transaction.id), ["g", "b", "c"], "the first row keeps the groupId, the others their earliest part's id")
        XCTAssertTrue(items.allSatisfy(\.isSplit))
        XCTAssertTrue(items.allSatisfy { $0.transaction.groupId == "g" })
    }

    func testSearchResults_HoldingPartOfASplit_ShowThePartAlone() {
        let items = SplitRowMerger.items(
            [part("a", createdAt: 1)],
            completeCounts: ["g": 2],
            calendar: calendar
        )

        XCTAssertEqual(items.map(\.transaction.id), ["a"])
        XCTAssertEqual(items.first?.isSplit, false)
    }

    func testSearchResults_HoldingTheWholeSplit_MergeIt() {
        let items = SplitRowMerger.items(
            [part("a", createdAt: 1), part("b", createdAt: 2)],
            completeCounts: ["g": 2],
            calendar: calendar
        )

        XCTAssertEqual(items.map(\.transaction.id), ["g"])
        XCTAssertEqual(items.first?.isSplit, true)
    }

    func testPartCounts_CountsPartsPerGroup() {
        XCTAssertEqual(
            SplitRowMerger.partCounts([part("a", createdAt: 1), part("b", createdAt: 2), plain("x")]),
            ["g": 2]
        )
    }
}

// MARK: - Private Methods

private extension SplitRowMergerTests {
    func plain(_ id: String) -> CoreDomain.Transaction {
        CoreDomain.Transaction(
            id: id,
            type: .expense,
            fromAmount: Amount(rawValue: 10_000),
            fromAccountId: "acc",
            date: Date(timeIntervalSince1970: 0)
        )
    }

    func part(
        _ id: String,
        createdAt: TimeInterval,
        account: String = "acc",
        date: Date = Date(timeIntervalSince1970: 0)
    ) -> CoreDomain.Transaction {
        CoreDomain.Transaction(
            id: id,
            type: .expense,
            fromAmount: Amount(rawValue: 10_000),
            fromAccountId: account,
            categoryId: "cat-\(id)",
            date: date,
            groupId: "g",
            createdAt: Date(timeIntervalSince1970: createdAt)
        )
    }
}
