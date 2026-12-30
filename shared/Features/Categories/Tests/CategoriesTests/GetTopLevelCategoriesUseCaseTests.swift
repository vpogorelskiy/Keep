import XCTest
import CoreDomain
@testable import Categories

final class GetTopLevelCategoriesUseCaseTests: XCTestCase {
    var sut: GetTopLevelCategoriesUseCaseImpl!
    var mockRepository: MockCategoryRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockCategoryRepository()
        sut = GetTopLevelCategoriesUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteReturnsOnlyTopLevelCategories() async throws {
        // Given
        let parent1 = SpendingCategory(id: "parent-1", name: "Food")
        let parent2 = SpendingCategory(id: "parent-2", name: "Transport")
        let subcategory1 = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        let subcategory2 = SpendingCategory(id: "sub-2", name: "Restaurants", parentCategoryId: "parent-1")
        mockRepository.categories = [parent1, parent2, subcategory1, subcategory2]

        // When
        let topLevelCategories = try await sut.execute()

        // Then
        XCTAssertEqual(topLevelCategories.count, 2)
        XCTAssertTrue(topLevelCategories.allSatisfy { $0.isTopLevel })
        XCTAssertTrue(topLevelCategories.contains { $0.id == "parent-1" })
        XCTAssertTrue(topLevelCategories.contains { $0.id == "parent-2" })
        XCTAssertFalse(topLevelCategories.contains { $0.id == "sub-1" })
        XCTAssertFalse(topLevelCategories.contains { $0.id == "sub-2" })
    }

    func testExecuteReturnsEmptyArrayWhenNoTopLevelCategories() async throws {
        // Given
        let subcategory1 = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        let subcategory2 = SpendingCategory(id: "sub-2", name: "Restaurants", parentCategoryId: "parent-1")
        mockRepository.categories = [subcategory1, subcategory2]

        // When
        let topLevelCategories = try await sut.execute()

        // Then
        XCTAssertTrue(topLevelCategories.isEmpty)
    }

    func testExecuteReturnsAllTopLevelCategoriesWhenMixed() async throws {
        // Given
        let parent1 = SpendingCategory(id: "parent-1", name: "Food")
        let parent2 = SpendingCategory(id: "parent-2", name: "Transport")
        let parent3 = SpendingCategory(id: "parent-3", name: "Entertainment")
        let subcategory = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        mockRepository.categories = [parent1, parent2, parent3, subcategory]

        // When
        let topLevelCategories = try await sut.execute()

        // Then
        XCTAssertEqual(topLevelCategories.count, 3)
        XCTAssertTrue(topLevelCategories.allSatisfy { $0.isTopLevel })
    }
}
