import XCTest

/// Temporary (KEEP-139): proves that a failing test turns the Android CI red. Reverted in the next commit.
final class DeliberatelyBrokenTests: XCTestCase {
    func testFails() {
        XCTFail("KEEP-139: this failure has to turn CI red")
    }
}
