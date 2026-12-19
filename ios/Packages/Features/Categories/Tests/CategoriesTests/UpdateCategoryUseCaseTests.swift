import XCTest
import CoreDomain
import CategoriesApi
@testable import Categories

final class UpdateCategoryUseCaseTests: XCTestCase {
    var sut: UpdateCategoryUseCaseImpl!
    var mockRepository: MockCategoryRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockCategoryRepository()
        sut = UpdateCategoryUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteUpdatesCategoryName() async throws {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]
        var updatedCategory = category
        updatedCategory.name = "Food & Dining"

        // When
        try await sut.execute(category: updatedCategory)

        // Then
        XCTAssertEqual(mockRepository.updatedCategories.count, 1)
        XCTAssertEqual(mockRepository.updatedCategories.first?.name, "Food & Dining")
    }

    func testExecuteUpdatesCategoryIcon() async throws {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]
        var updatedCategory = category
        updatedCategory.icon = "fork.knife"

        // When
        try await sut.execute(category: updatedCategory)

        // Then
        let updated = mockRepository.updatedCategories.first
        XCTAssertEqual(updated?.icon, "fork.knife")
    }

    func testExecuteUpdatesCategoryToAddParent() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let category = SpendingCategory(id: "cat-1", name: "Groceries")
        mockRepository.categories = [parent, category]
        var updatedCategory = category
        updatedCategory.parentCategoryId = "parent-1"

        // When
        try await sut.execute(category: updatedCategory)

        // Then
        XCTAssertEqual(mockRepository.updatedCategories.first?.parentCategoryId, "parent-1")
    }

    func testExecuteUpdatesCategoryToRemoveParent() async throws {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Groceries", parentCategoryId: "parent-1")
        mockRepository.categories = [category]
        var updatedCategory = category
        updatedCategory.parentCategoryId = nil

        // When
        try await sut.execute(category: updatedCategory)

        // Then
        XCTAssertNil(mockRepository.updatedCategories.first?.parentCategoryId)
    }

    // MARK: - Validation Tests

    func testExecuteThrowsErrorForEmptyName() async {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]
        var updatedCategory = category
        updatedCategory.name = ""

        // When/Then
        do {
            try await sut.execute(category: updatedCategory)
            XCTFail("Expected error to be thrown for empty name")
        } catch let error as CategoryError {
            XCTAssertEqual(error, .invalidName)
        } catch {
            XCTFail("Expected CategoryError.invalidName, got \(error)")
        }
    }

    func testExecuteThrowsErrorForSelfAsParent() async {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]
        var updatedCategory = category
        updatedCategory.parentCategoryId = "cat-1" // Self-reference

        // When/Then
        do {
            try await sut.execute(category: updatedCategory)
            XCTFail("Expected error to be thrown for self as parent")
        } catch let error as CategoryError {
            XCTAssertEqual(error, .circularReference)
        } catch {
            XCTFail("Expected CategoryError.circularReference, got \(error)")
        }
    }

    func testExecuteThrowsErrorForNonExistentParent() async {
        // Given
        let category = SpendingCategory(id: "cat-1", name: "Food")
        mockRepository.categories = [category]
        var updatedCategory = category
        updatedCategory.parentCategoryId = "non-existent"

        // When/Then
        do {
            try await sut.execute(category: updatedCategory)
            XCTFail("Expected error to be thrown for non-existent parent")
        } catch let error as CategoryError {
            XCTAssertEqual(error, .parentNotFound)
        } catch {
            XCTFail("Expected CategoryError.parentNotFound, got \(error)")
        }
    }

    func testExecuteThrowsErrorForSubcategoryAsParent() async {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let subcategory = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        let category = SpendingCategory(id: "sub-2", name: "Transport", parentCategoryId: "sub-1")
        mockRepository.categories = [parent, subcategory, category]
        
        var updatedCategory = parent
        updatedCategory.parentCategoryId = "sub-2" // Try to set sub-sub-category as parent

        // When/Then
        do {
            try await sut.execute(category: updatedCategory)
            XCTFail("Expected error to be thrown for subcategory as parent")
        } catch let error as CategoryError {
            XCTAssertEqual(error, .circularReference)
        } catch {
            XCTFail("Expected CategoryError.circularReference, got \(error)")
        }
    }
}
