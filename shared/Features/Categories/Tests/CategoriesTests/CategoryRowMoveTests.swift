@testable import Categories
import XCTest

final class CategoryRowMoveTests: XCTestCase {
    // Rows: 0 food, 1 cafe, 2 groceries, 3 lunch, 4 home, 5 car, 6 fuel
    private let sections = [
        CategoryRowMoveTests.section("food", children: ["cafe", "groceries", "lunch"]),
        CategoryRowMoveTests.section("home", children: []),
        CategoryRowMoveTests.section("car", children: ["fuel"])
    ]

    func testChildMovesDownWithinItsSection() {
        XCTAssertEqual(move(from: 1, to: 3), .child(sectionId: "food", from: 0, to: 1))
        XCTAssertEqual(move(from: 1, to: 4), .child(sectionId: "food", from: 0, to: 2))
    }

    func testChildMovesUpWithinItsSection() {
        XCTAssertEqual(move(from: 3, to: 1), .child(sectionId: "food", from: 2, to: 0))
    }

    func testChildDroppedOutsideItsSection_StopsAtItsEdge() {
        XCTAssertEqual(move(from: 1, to: 7), .child(sectionId: "food", from: 0, to: 2))
        XCTAssertEqual(move(from: 3, to: 0), .child(sectionId: "food", from: 2, to: 0))
        XCTAssertNil(move(from: 6, to: 0), "the section's only subcategory has nowhere to go")
    }

    func testSectionMovesUp() {
        XCTAssertEqual(move(from: 5, to: 0), .section(from: 2, to: 0))
        XCTAssertEqual(move(from: 4, to: 0), .section(from: 1, to: 0))
    }

    func testSectionMovesDown() {
        XCTAssertEqual(move(from: 0, to: 5), .section(from: 0, to: 1))
        XCTAssertEqual(move(from: 0, to: 7), .section(from: 0, to: 2))
    }

    func testSectionDroppedAmongAnotherOnesSubcategories_LandsAfterThatSection() {
        XCTAssertEqual(move(from: 5, to: 2), .section(from: 2, to: 1))
    }

    func testDropInPlace_MovesNothing() {
        XCTAssertNil(move(from: 0, to: 0))
        XCTAssertNil(move(from: 0, to: 3), "among its own subcategories")
        XCTAssertNil(move(from: 2, to: 2))
        XCTAssertNil(move(from: 2, to: 3))
    }

    func testRowOutsideTheList_MovesNothing() {
        XCTAssertNil(move(from: 7, to: 0))
        XCTAssertNil(CategoryRowMove(sections: [], source: 0, destination: 0))
    }
}

// MARK: - Private Methods

private extension CategoryRowMoveTests {
    func move(from source: Int, to destination: Int) -> CategoryRowMove? {
        CategoryRowMove(sections: sections, source: source, destination: destination)
    }

    static func section(_ id: String, children: [String]) -> CategorySectionViewModel {
        CategorySectionViewModel(
            root: CategoryRowViewModel(id: id, name: id, level: 0),
            children: children.map { CategoryRowViewModel(id: $0, name: $0, level: 1) }
        )
    }
}
