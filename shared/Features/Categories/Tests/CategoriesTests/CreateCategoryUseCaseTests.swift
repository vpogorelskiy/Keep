import XCTest
import CoreDomain
import CategoriesApi
@testable import Categories

final class CreateCategoryUseCaseTests: XCTestCase {
    var sut: CreateCategoryUseCaseImpl!
    var mockRepository: MockCategoryRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockCategoryRepository()
        sut = CreateCategoryUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteCreatesTopLevelCategory() async throws {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")

        // When
        try await sut.execute(category: category)

        // Then
        XCTAssertEqual(mockRepository.createdCategories.count, 1)
        XCTAssertEqual(mockRepository.createdCategories.first?.id, "cat-1")
        XCTAssertEqual(mockRepository.createdCategories.first?.name, "Food")
        XCTAssertNil(mockRepository.createdCategories.first?.parentCategoryId)
    }

    func testExecuteCreatesSubcategoryWithValidParent() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        mockRepository.categories = [parent]
        let subcategory = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")

        // When
        try await sut.execute(category: subcategory)

        // Then
        XCTAssertEqual(mockRepository.createdCategories.count, 1)
        XCTAssertEqual(mockRepository.createdCategories.first?.parentCategoryId, "parent-1")
    }

    func testExecuteCreatesCategoryWithIcon() async throws {
        // Given
        let category = SpendingCategory(
            id: "cat-1",
            name: "Food",
            parentCategoryId: nil,
            icon: "fork.knife"
        )

        // When
        try await sut.execute(category: category)

        // Then
        let created = mockRepository.createdCategories.first
        XCTAssertEqual(created?.icon, "fork.knife")
    }

    // MARK: - Validation Tests

    func testExecuteThrowsErrorForEmptyName() async {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "")

        // When/Then
        do {
            try await sut.execute(category: category)
            XCTFail("Expected error to be thrown for empty name")
        } catch let error as CategoryError {
            XCTAssertEqual(error, .invalidName)
        } catch {
            XCTFail("Expected CategoryError.invalidName, got \(error)")
        }
    }

    func testExecuteThrowsErrorForWhitespaceOnlyName() async {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "   ")

        // When/Then
        do {
            try await sut.execute(category: category)
            XCTFail("Expected error to be thrown for whitespace-only name")
        } catch let error as CategoryError {
            XCTAssertEqual(error, .invalidName)
        } catch {
            XCTFail("Expected CategoryError.invalidName, got \(error)")
        }
    }

    func testExecuteThrowsErrorForNonExistentParent() async {
        // Given
        let subcategory = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "non-existent")

        // When/Then
        do {
            try await sut.execute(category: subcategory)
            XCTFail("Expected error to be thrown for non-existent parent")
        } catch let error as CategoryError {
            XCTAssertEqual(error, .parentNotFound)
        } catch {
            XCTFail("Expected CategoryError.parentNotFound, got \(error)")
        }
    }

    func testExecuteAllowsNestedSubcategories() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let subcategory = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        mockRepository.categories = [parent, subcategory]
        
        // Create a subcategory of a subcategory (nested)
        let nestedSubcategory = SpendingCategory(id: "nested-1", name: "Organic", parentCategoryId: "sub-1")

        // When
        try await sut.execute(category: nestedSubcategory)

        // Then - nested subcategories should be allowed
        XCTAssertEqual(mockRepository.createdCategories.count, 1)
        XCTAssertEqual(mockRepository.createdCategories.first?.parentCategoryId, "sub-1")
    }

    // MARK: - Edge Cases

    func testExecuteCreatesCategoryWithLongName() async throws {
        // Given
        let longName = String(repeating: "A", count: 100)
        let category = SpendingCategory(id: "cat-1", name: longName)

        // When
        try await sut.execute(category: category)

        // Then
        XCTAssertEqual(mockRepository.createdCategories.first?.name, longName)
    }

    func testExecuteCreatesMultipleCategories() async throws {
        // Given
        let category1 = SpendingCategory(id: "cat-1", name: "Food")
        let category2 = SpendingCategory(id: "cat-2", name: "Transport")
        let category3 = SpendingCategory(id: "cat-3", name: "Entertainment")

        // When
        try await sut.execute(category: category1)
        try await sut.execute(category: category2)
        try await sut.execute(category: category3)

        // Then
        XCTAssertEqual(mockRepository.createdCategories.count, 3)
    }
}
