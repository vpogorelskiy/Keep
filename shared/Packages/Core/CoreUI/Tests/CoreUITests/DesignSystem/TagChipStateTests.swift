import XCTest
@testable import CoreUI

final class TagChipStateTests: XCTestCase {
    // MARK: - Public Methods

    func testSelectedTagsComeFirstAndSorted() {
        let row = TagChipState.row(selected: ["work", "family"], recent: [], all: [])

        XCTAssertEqual(row, [
            TagChipState(value: "family", isSelected: true),
            TagChipState(value: "work", isSelected: true)
        ])
    }

    func testRecentTagsComeBeforeOtherTagsAndSkipSelected() {
        let row = TagChipState.row(selected: ["a"], recent: ["z", "a"], all: ["a", "b", "z"])

        XCTAssertEqual(row, [
            TagChipState(value: "a", isSelected: true),
            TagChipState(value: "z", isSelected: false),
            TagChipState(value: "b", isSelected: false)
        ])
    }

    func testSuggestionsStopAtFive() {
        let row = TagChipState.row(
            selected: ["picked"],
            recent: ["r1", "r2", "r3", "r4", "r5", "r6"],
            all: ["other"]
        )

        XCTAssertEqual(row.map(\.value), ["picked", "r1", "r2", "r3", "r4", "r5"])
    }

    func testOtherTagsFillUpToFive() {
        let row = TagChipState.row(selected: [], recent: ["r1"], all: ["a", "b", "c", "d", "e", "f"])

        XCTAssertEqual(row.map(\.value), ["r1", "a", "b", "c", "d"])
    }
}
