import XCTest
import CoreDomain

final class TransactionPredicateTests: XCTestCase {
    private let sample = Transaction(
        id: "t1",
        type: .expense,
        fromAmount: 10,
        toAmount: 0,
        fromAccountId: "acc-1",
        toAccountId: "",
        date: Date(),
        isDraft: false
    )

    func test_isDraft_matchesTrue() {
        let draft = Transaction(
            id: "d1",
            type: .expense,
            fromAmount: 5,
            toAmount: 0,
            fromAccountId: "acc-1",
            toAccountId: "",
            date: Date(),
            isDraft: true
        )
        XCTAssertTrue(TransactionPredicate.isDraft(true).matches(draft))
        XCTAssertFalse(TransactionPredicate.isDraft(false).matches(draft))
    }

    func test_isDraft_matchesFalse() {
        XCTAssertTrue(TransactionPredicate.isDraft(false).matches(sample))
        XCTAssertFalse(TransactionPredicate.isDraft(true).matches(sample))
    }
}
