import CoreUtilities
import XCTest
@testable import Tags

final class GetRecentTagsUseCaseImplTests: XCTestCase {
    func testExecute_ReturnsStoredRecentTags() {
        var storage: UserDefaultsStorageProtocol = MockUserDefaultsStorage()
        storage.recentTags = ["coffee", "work"]
        let sut = GetRecentTagsUseCaseImpl(userDefaultsStorage: storage)

        XCTAssertEqual(sut.execute(), ["coffee", "work"])
    }

    func testExecute_ReturnsEmptyWhenNothingStored() {
        let sut = GetRecentTagsUseCaseImpl(userDefaultsStorage: MockUserDefaultsStorage())

        XCTAssertEqual(sut.execute(), [])
    }
}
