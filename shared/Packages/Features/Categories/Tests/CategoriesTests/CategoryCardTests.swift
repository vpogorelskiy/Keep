import XCTest
@testable import Categories

/// Which categories share a card in the Android list.
final class CategoryCardTests: XCTestCase {
    func testCards_groupRunsOfCategoriesWithoutSubcategories() {
        let sections = [section("a"), section("b"), section("c", children: ["c1"]), section("d"), section("e", children: ["e1"])]

        let cards = CategoryCard.cards(of: sections)

        XCTAssertEqual(cards.map { $0.sections.map(\.id) }, [["a", "b"], ["c"], ["d"], ["e"]])
        XCTAssertEqual(cards.map(\.id), ["a", "c", "d", "e"])
    }

    func testCards_ofNoSections_isEmpty() {
        XCTAssertTrue(CategoryCard.cards(of: []).isEmpty)
    }
}

// MARK: - Private Methods

private extension CategoryCardTests {
    func section(
        _ id: String,
        children: [String] = []
    ) -> CategorySectionViewModel {
        CategorySectionViewModel(
            root: CategoryRowViewModel(id: id, name: id, level: 0),
            children: children.map { CategoryRowViewModel(id: $0, name: $0, level: 1) }
        )
    }
}
