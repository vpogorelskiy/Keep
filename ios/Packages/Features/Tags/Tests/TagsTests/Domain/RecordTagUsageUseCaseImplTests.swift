import CoreUtilities
import XCTest
@testable import Tags

final class RecordTagUsageUseCaseImplTests: XCTestCase {
    var storage: MockUserDefaultsStorage!

    override func setUp() {
        super.setUp()
        storage = MockUserDefaultsStorage()
    }

    override func tearDown() {
        storage = nil
        super.tearDown()
    }

    func testExecute_NormalizesAndDeduplicatesTags() {
        let sut = RecordTagUsageUseCaseImpl(userDefaultsStorage: storage)

        sut.execute(tags: ["  Coffee ", "coffee", "", "   "])

        XCTAssertEqual(storage.recentTags, ["coffee"])
    }

    func testExecute_PutsMostRecentTagFirst() {
        let sut = RecordTagUsageUseCaseImpl(userDefaultsStorage: storage)

        sut.execute(tags: ["a", "b"])

        XCTAssertEqual(storage.recentTags, ["b", "a"])
    }

    func testExecute_MovesExistingTagToFront() {
        storage.recentTags = ["a", "b", "c"]
        let sut = RecordTagUsageUseCaseImpl(userDefaultsStorage: storage)

        sut.execute(tags: ["c"])

        XCTAssertEqual(storage.recentTags, ["c", "a", "b"])
    }

    func testExecute_CapsRecentTagsAtMaxCount() {
        storage.recentTags = ["a", "b"]
        let sut = RecordTagUsageUseCaseImpl(userDefaultsStorage: storage, maxCount: 3)

        sut.execute(tags: ["c", "d"])

        XCTAssertEqual(storage.recentTags, ["d", "c", "a"])
    }
}
