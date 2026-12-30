import CoreDomain
import XCTest
@testable import Overview

final class CategoryAmountTreeTests: XCTestCase {
    func testOwnAmountIsOnlyWhatWasAssignedToTheCategory() {
        XCTAssertEqual(sut.ownAmount(of: "food"), -25)
        XCTAssertEqual(sut.ownAmount(of: "home"), 0)
    }

    func testSubtreeAmountIncludesAllLevels() {
        XCTAssertEqual(sut.subtreeAmount(of: "food"), -25 - 30 - 10 - 5)
        XCTAssertEqual(sut.subtreeAmount(of: "groceries"), -30 - 5)
    }

    func testDescendantsAmountExcludesTheCategoryItself() {
        XCTAssertEqual(sut.descendantsAmount(of: "food"), -45)
        XCTAssertEqual(sut.descendantsAmount(of: "restaurants"), 0)
    }

    func testSubtreeIdsIncludeTheCategoryAndAllDescendants() {
        XCTAssertEqual(sut.subtreeIds(of: "food"), ["food", "groceries", "fruit", "restaurants"])
        XCTAssertEqual(sut.subtreeIds(of: "home"), ["home"])
    }
}

// MARK: - Private Methods

private extension CategoryAmountTreeTests {
    /// Food (own −25) → Groceries (−30) → Fruit (−5); Food → Restaurants (−10); Home (nothing).
    var sut: CategoryAmountTree {
        CategoryAmountTree(
            categories: [
                SpendingCategory(id: "food", name: "Food", parentCategoryId: nil),
                SpendingCategory(id: "groceries", name: "Groceries", parentCategoryId: "food"),
                SpendingCategory(id: "fruit", name: "Fruit", parentCategoryId: "groceries"),
                SpendingCategory(id: "restaurants", name: "Restaurants", parentCategoryId: "food"),
                SpendingCategory(id: "home", name: "Home", parentCategoryId: nil)
            ],
            ownAmounts: ["food": -25, "groceries": -30, "fruit": -5, "restaurants": -10]
        )
    }
}
