import XCTest
import CoreDomain
@testable import Categories

final class GetSubcategoriesUseCaseTests: XCTestCase {
    var sut: GetSubcategoriesUseCaseImpl!
    var mockRepository: MockCategoryRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockCategoryRepository()
        sut = GetSubcategoriesUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteReturnsSubcategoriesForParent() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let subcategory1 = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        let subcategory2 = SpendingCategory(id: "sub-2", name: "Restaurants", parentCategoryId: "parent-1")
        let otherSubcategory = SpendingCategory(id: "sub-3", name: "Gas", parentCategoryId: "parent-2")
        mockRepository.categories = [parent, subcategory1, subcategory2, otherSubcategory]

        // When
        let subcategories = try await sut.execute(parentId: "parent-1")

        // Then
        XCTAssertEqual(subcategories.count, 2)
        XCTAssertTrue(subcategories.contains { $0.id == "sub-1" })
        XCTAssertTrue(subcategories.contains { $0.id == "sub-2" })
        XCTAssertFalse(subcategories.contains { $0.id == "sub-3" })
        XCTAssertTrue(subcategories.allSatisfy { $0.parentCategoryId == "parent-1" })
    }

    func testExecuteReturnsEmptyArrayWhenNoSubcategories() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        mockRepository.categories = [parent]

        // When
        let subcategories = try await sut.execute(parentId: "parent-1")

        // Then
        XCTAssertTrue(subcategories.isEmpty)
    }

    func testExecuteReturnsEmptyArrayForNonExistentParent() async throws {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]

        // When
        let subcategories = try await sut.execute(parentId: "non-existent")

        // Then
        XCTAssertTrue(subcategories.isEmpty)
    }

    func testExecuteReturnsMultipleSubcategoriesForParent() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let subcategories = (1...10).map { index in
            SpendingCategory(id: "sub-\(index)", name: "Subcategory \(index)", parentCategoryId: "parent-1")
        }
        mockRepository.categories = [parent] + subcategories

        // When
        let result = try await sut.execute(parentId: "parent-1")

        // Then
        XCTAssertEqual(result.count, 10)
        XCTAssertTrue(result.allSatisfy { $0.parentCategoryId == "parent-1" })
    }
}
