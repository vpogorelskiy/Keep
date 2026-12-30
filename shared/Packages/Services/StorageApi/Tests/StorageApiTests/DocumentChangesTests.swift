import StorageApi
import XCTest

final class DocumentChangesTests: XCTestCase {
    func testAll_touchesEveryCollection() {
        XCTAssertTrue(DocumentChanges.all.touches([.recurringRule]))
    }

    func testEntities_touchesOnlyCollectionsWithChangedIds() {
        let changes = DocumentChanges.entities([.transaction: ["t1"], .account: []])

        XCTAssertTrue(changes.touches([.recurringRule, .transaction]))
        XCTAssertFalse(changes.touches([.recurringRule]))
        XCTAssertFalse(changes.touches([.account]), "an empty id set changed nothing")
        XCTAssertFalse(DocumentChanges.entities([:]).touches([.transaction]))
    }
}
