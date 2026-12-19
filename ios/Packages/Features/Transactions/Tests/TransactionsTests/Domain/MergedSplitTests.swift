import CoreDomain
import TransactionsApi
import XCTest

final class MergedSplitTests: XCTestCase {
    func testNoParts_IsNil() {
        XCTAssertNil(CoreDomain.Transaction.mergedSplit([]))
    }

    func testPartsThatAgree_ShareTheirFields() throws {
        let merged = try XCTUnwrap(CoreDomain.Transaction.mergedSplit([
            part(id: "a", createdAt: 1, description: "Lunch", notes: "Team", tags: ["work"]),
            part(id: "b", createdAt: 2, description: "Lunch", notes: "Team", tags: ["work"])
        ]))

        XCTAssertEqual(merged.description, "Lunch")
        XCTAssertEqual(merged.notes, "Team")
        XCTAssertEqual(merged.tags, ["work"])
        XCTAssertEqual(merged.type, .expense)
        XCTAssertEqual(merged.fromAccountId, "acc")
    }

    func testPartsThatDisagree_TakeTheLongestTextsAndEveryTag() throws {
        let merged = try XCTUnwrap(CoreDomain.Transaction.mergedSplit([
            part(id: "b", createdAt: 2, description: "Lunch with Ana", notes: nil, tags: ["Work", "food"]),
            part(id: "a", createdAt: 1, description: "Lunch", notes: "Paid by card", tags: ["work", " trip "])
        ]))

        XCTAssertEqual(merged.description, "Lunch with Ana")
        XCTAssertEqual(merged.notes, "Paid by card")
        XCTAssertEqual(merged.tags, ["food", "trip", "work"], "normalized, deduplicated and sorted")
    }

    func testTypeAccountAndDate_ComeFromTheEarliestPart() throws {
        let early = Date(timeIntervalSince1970: 1_000)
        let merged = try XCTUnwrap(CoreDomain.Transaction.mergedSplit([
            part(id: "b", createdAt: 2, account: "other", date: Date(timeIntervalSince1970: 2_000)),
            part(id: "a", createdAt: 1, account: "acc", date: early)
        ]))

        XCTAssertEqual(merged.fromAccountId, "acc")
        XCTAssertEqual(merged.date, early)
    }

    func testLongestText_PrefersTheFirstOnATie_AndIgnoresEmptyValues() {
        XCTAssertEqual(CoreDomain.Transaction.longestText(["abc", "xyz"]), "abc")
        XCTAssertEqual(CoreDomain.Transaction.longestText([nil, "", "a"]), "a")
        XCTAssertNil(CoreDomain.Transaction.longestText([nil, ""]))
    }

    func testMergedSplit_SumsTheAmountsAndHasNoCategory() throws {
        let merged = try XCTUnwrap(CoreDomain.Transaction.mergedSplit([
            part(id: "a", createdAt: 1, amount: Amount(rawValue: 400_000), category: "food"),
            part(id: "b", createdAt: 2, amount: Amount(rawValue: 600_000), category: "home")
        ]))

        XCTAssertEqual(merged.id, "group")
        XCTAssertEqual(merged.groupId, "group")
        XCTAssertEqual(merged.fromAmount, Amount(rawValue: 1_000_000))
        XCTAssertNil(merged.categoryId)
        XCTAssertEqual(merged.createdAt, Date(timeIntervalSince1970: 1))
    }
}

// MARK: - Private Methods

private extension MergedSplitTests {
    func part(
        id: String,
        createdAt: TimeInterval,
        amount: Amount = Amount(rawValue: 10_000),
        account: String = "acc",
        category: String? = nil,
        date: Date = Date(timeIntervalSince1970: 0),
        description: String? = nil,
        notes: String? = nil,
        tags: [String] = []
    ) -> CoreDomain.Transaction {
        CoreDomain.Transaction(
            id: id,
            type: .expense,
            fromAmount: amount,
            fromAccountId: account,
            categoryId: category,
            description: description,
            notes: notes,
            date: date,
            tags: tags,
            groupId: "group",
            createdAt: Date(timeIntervalSince1970: createdAt)
        )
    }
}
