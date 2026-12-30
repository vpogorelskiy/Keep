import StorageApi
import XCTest

final class SyncStatusTests: XCTestCase {
    func testSyncStatusEquatable() {
        XCTAssertEqual(SyncStatus.idle, SyncStatus.idle)
        XCTAssertEqual(SyncStatus.syncing, SyncStatus.syncing)
        XCTAssertEqual(SyncStatus.synced, SyncStatus.synced)
        XCTAssertEqual(SyncStatus.error("test"), SyncStatus.error("test"))
        XCTAssertNotEqual(SyncStatus.idle, SyncStatus.synced)
    }
}
