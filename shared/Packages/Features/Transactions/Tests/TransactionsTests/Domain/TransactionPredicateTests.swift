import CoreDomain
import XCTest

final class TransactionPredicateTests: XCTestCase {
    // MARK: - groupId(_:)

    func testGroupId_matchesPartsOfThatSplit() {
        let transaction = Transaction(
            type: .expense, fromAmount: 10, fromAccountId: "acc1", groupId: "group1"
        )
        XCTAssertTrue(TransactionPredicate.groupId("group1").matches(transaction))
    }

    func testGroupId_doesNotMatchAnotherSplit() {
        let transaction = Transaction(
            type: .expense, fromAmount: 10, fromAccountId: "acc1", groupId: "group2"
        )
        XCTAssertFalse(TransactionPredicate.groupId("group1").matches(transaction))
    }

    func testGroupId_doesNotMatchAStandaloneTransaction() {
        let transaction = Transaction(type: .expense, fromAmount: 10, fromAccountId: "acc1")
        XCTAssertFalse(TransactionPredicate.groupId("group1").matches(transaction))
    }
}
