@testable import CoreUtilities
import Foundation
import XCTest

/// Arrays and dictionaries in the preferences. Android's store drops them without an error unless they're text.
final class UserDefaultsStorageCollectionTests: XCTestCase {
    private var suiteName: String!
    private var defaults: Foundation.UserDefaults!
    private var sut: UserDefaultsStorage!

    override func setUp() async throws {
        suiteName = "UserDefaultsStorageCollectionTests.\(UUID().uuidString)"
        defaults = Foundation.UserDefaults(suiteName: suiteName)
        sut = UserDefaultsStorage(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testCollections_comeBackAsTheyWere() {
        sut.set(["USD", "EUR"], forKey: "pinned")
        sut.set(["food": 0, "health": 1], forKey: "order")

        XCTAssertEqual(sut.value(forKey: "pinned"), ["USD", "EUR"])
        XCTAssertEqual(sut.value(forKey: "order"), ["food": 0, "health": 1])
    }

    func testCollections_areTextOnAndroidOnly() {
        sut.set(["USD"], forKey: "pinned")

        #if os(Android)
        XCTAssertEqual(defaults.object(forKey: "pinned") as? String, "[\"USD\"]")
        #else
        XCTAssertEqual(defaults.object(forKey: "pinned") as? [String], ["USD"])
        #endif
    }

    func testTextThatLooksLikeACollection_staysText() {
        sut.set("[\"USD\"]", forKey: "note")

        XCTAssertEqual(sut.value(forKey: "note"), "[\"USD\"]")
    }
}
