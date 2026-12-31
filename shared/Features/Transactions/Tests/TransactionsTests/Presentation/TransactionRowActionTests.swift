import XCTest
@testable import Transactions

/// The swipes and the long-press menu share these lists.
final class TransactionRowActionTests: XCTestCase {
    func testSavedTransaction_offersFavoriteCopyAndDelete() {
        XCTAssertEqual(TransactionRowAction.leading(isDraft: false), [.favorite])
        XCTAssertEqual(TransactionRowAction.trailing(isDraft: false, isRecurringDraft: false), [.delete, .copy])
    }

    func testDraft_offersConfirmAndDelete() {
        XCTAssertEqual(TransactionRowAction.leading(isDraft: true), [.confirm])
        XCTAssertEqual(TransactionRowAction.trailing(isDraft: true, isRecurringDraft: false), [.delete])
    }

    func testRecurringDraft_offersSkipInsteadOfDelete() {
        XCTAssertEqual(TransactionRowAction.trailing(isDraft: true, isRecurringDraft: true), [.skip])
    }
}
