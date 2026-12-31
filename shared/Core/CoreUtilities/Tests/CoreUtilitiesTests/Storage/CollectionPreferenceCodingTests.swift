@testable import CoreUtilities
import XCTest

final class CollectionPreferenceCodingTests: XCTestCase {
    func testCollections_comeBackAsTheyWere() throws {
        try assertRoundTrip(["USD", "EUR"])
        try assertRoundTrip([String]())
        try assertRoundTrip(["food": 0, "health": 1])
        try assertRoundTrip(["RSD": 117.18, "EUR": 1])
    }

    func testSingleValues_areStoredAsTheyAre() throws {
        XCTAssertNil(try CollectionPreferenceCoding.text(for: "[\"USD\"]"))
        XCTAssertNil(try CollectionPreferenceCoding.text(for: 3))
        XCTAssertNil(try CollectionPreferenceCoding.text(for: true))
        XCTAssertNil(try CollectionPreferenceCoding.text(for: Data([1, 2])))
        XCTAssertNil(try CollectionPreferenceCoding.text(for: Date()))
    }

    func testReadingASingleValue_leavesTheTextAlone() throws {
        let string: String? = try CollectionPreferenceCoding.value(from: "[\"USD\"]")
        let number: Int? = try CollectionPreferenceCoding.value(from: "3")

        XCTAssertNil(string)
        XCTAssertNil(number)
    }

    func testReadingBrokenText_throws() {
        XCTAssertThrowsError(try CollectionPreferenceCoding.value(from: "USD") as [String]?)
    }
}

// MARK: - Private Methods

private extension CollectionPreferenceCodingTests {
    func assertRoundTrip<T: Equatable>(
        _ value: T,
        line: UInt = #line
    ) throws {
        let text = try XCTUnwrap(CollectionPreferenceCoding.text(for: value), line: line)
        let restored: T? = try CollectionPreferenceCoding.value(from: text)
        XCTAssertEqual(restored, value, line: line)
    }
}
