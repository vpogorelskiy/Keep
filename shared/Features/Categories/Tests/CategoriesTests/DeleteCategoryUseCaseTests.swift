import XCTest
import CoreDomain
@testable import Categories

final class DeleteCategoryUseCaseTests: XCTestCase {
    var sut: DeleteCategoryUseCaseImpl!
    var mockRepository: MockCategoryRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockCategoryRepository()
        sut = DeleteCategoryUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteDeletesTopLevelCategoryWithoutSubcategories() async throws {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]

        // When
        try await sut.execute(id: "cat-1")

        // Then
        XCTAssertEqual(mockRepository.deletedIds.count, 1)
        XCTAssertEqual(mockRepository.deletedIds.first, "cat-1")
    }

    func testExecuteDeletesSubcategory() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let subcategory = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        mockRepository.categories = [parent, subcategory]

        // When
        try await sut.execute(id: "sub-1")

        // Then
        XCTAssertEqual(mockRepository.deletedIds.count, 1)
        XCTAssertEqual(mockRepository.deletedIds.first, "sub-1")
    }

    // MARK: - Recursive Deletion Tests

    func testExecuteDeletesCategoryAndSubcategoriesRecursively() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let subcategory1 = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        let subcategory2 = SpendingCategory(id: "sub-2", name: "Restaurants", parentCategoryId: "parent-1")
        mockRepository.categories = [parent, subcategory1, subcategory2]

        // When
        try await sut.execute(id: "parent-1")

        // Then - should delete subcategories first, then the parent
        XCTAssertEqual(mockRepository.deletedIds.count, 3)
        XCTAssertTrue(mockRepository.deletedIds.contains("sub-1"))
        XCTAssertTrue(mockRepository.deletedIds.contains("sub-2"))
        XCTAssertTrue(mockRepository.deletedIds.contains("parent-1"))
    }

    func testExecuteAllowsDeletionWhenSubcategoriesListIsEmpty() async throws {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]
        // Mock repository returns empty array for subcategories

        // When
        try await sut.execute(id: "cat-1")

        // Then
        XCTAssertEqual(mockRepository.deletedIds.count, 1)
    }

    // MARK: - Edge Cases

    func testExecuteDeletesMultipleCategories() async throws {
        // Given
        let category1 = SpendingCategory(id: "cat-1", name: "Food")
        let category2 = SpendingCategory(id: "cat-2", name: "Transport")
        mockRepository.categories = [category1, category2]

        // When
        try await sut.execute(id: "cat-1")
        try await sut.execute(id: "cat-2")

        // Then
        XCTAssertEqual(mockRepository.deletedIds.count, 2)
        XCTAssertTrue(mockRepository.deletedIds.contains("cat-1"))
        XCTAssertTrue(mockRepository.deletedIds.contains("cat-2"))
    }
}
