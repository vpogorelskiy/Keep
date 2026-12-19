import CoreDomain
@testable import SQLiteStore
import XCTest

final class ReferenceRepairTests: XCTestCase {
    func testRepairedCategories_OrphanSubcategoryBecomesTopLevel() {
        let categories = [
            SpendingCategory(id: "food", name: "Food"),
            SpendingCategory(id: "coffee", name: "Coffee", parentCategoryId: "food"),
            SpendingCategory(id: "taxi", name: "Taxi", parentCategoryId: "deleted-transport")
        ]

        let repaired = Dictionary(uniqueKeysWithValues: ReferenceRepair.repairedCategories(categories).map { ($0.id, $0) })

        XCTAssertEqual(repaired["coffee"]?.parentCategoryId, "food")
        XCTAssertNil(repaired["taxi"]?.parentCategoryId)
    }

    func testRepairedTransactions_MissingCategoryBecomesNil() {
        let transaction = Transaction(
            id: "t1",
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            categoryId: "deleted-category"
        )

        let repaired = repair([transaction])

        XCTAssertEqual(repaired.count, 1)
        XCTAssertNil(repaired[0].categoryId)
    }

    func testRepairedTransactions_KeepsExistingReferences() {
        let transaction = Transaction(
            id: "t1",
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            categoryId: "food"
        )

        let repaired = repair([transaction])

        XCTAssertEqual(repaired.first?.categoryId, "food")
    }

    func testRepairedTransactions_DropsTransactionsOfMissingAccount() {
        let onDeletedAccount = Transaction(id: "t1", type: .expense, fromAmount: 10, fromAccountId: "deleted")
        let transferToDeleted = Transaction(
            id: "t2",
            type: .transfer,
            fromAmount: 10,
            toAmount: 10,
            fromAccountId: "cash",
            toAccountId: "deleted"
        )
        let valid = Transaction(id: "t3", type: .expense, fromAmount: 10, fromAccountId: "cash")

        XCTAssertEqual(repair([onDeletedAccount, transferToDeleted, valid]).map(\.id), ["t3"])
    }

    func testRepairedTransactions_KeepsTheOtherPartsOfASplitWhenOneIsDropped() {
        let kept = Transaction(id: "a", type: .expense, fromAmount: 10, fromAccountId: "cash", groupId: "g")
        let dropped = Transaction(id: "b", type: .expense, fromAmount: 20, fromAccountId: "deleted", groupId: "g")

        let repaired = repair([kept, dropped])

        XCTAssertEqual(repaired.map(\.id), ["a"], "a part stands alone: there's no parent to keep consistent")
        XCTAssertEqual(repaired.first?.groupId, "g")
    }
}

// MARK: - Helpers

private extension ReferenceRepairTests {
    func repair(_ transactions: [Transaction]) -> [Transaction] {
        ReferenceRepair.repairedTransactions(
            transactions,
            accountIds: ["cash"],
            categoryIds: ["food"]
        )
    }
}
