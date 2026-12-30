import XCTest
import CoreDomain
@testable import Categories

final class GetCategoriesUseCaseTests: XCTestCase {
    var sut: GetCategoriesUseCaseImpl!
    var mockRepository: MockCategoryRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockCategoryRepository()
        sut = GetCategoriesUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteReturnsAllCategories() async throws {
        // Given
        let category1 = SpendingCategory(id: "1", name: "Food")
        let category2 = SpendingCategory(id: "2", name: "Transport")
        let category3 = SpendingCategory(id: "3", name: "Entertainment")
        mockRepository.categories = [category1, category2, category3]

        // When
        let categories = try await sut.execute()

        // Then
        XCTAssertEqual(categories.count, 3)
        XCTAssertTrue(categories.contains { $0.id == "1" })
        XCTAssertTrue(categories.contains { $0.id == "2" })
        XCTAssertTrue(categories.contains { $0.id == "3" })
    }

    func testExecuteReturnsEmptyArrayWhenNoCategories() async throws {
        // Given
        mockRepository.categories = []

        // When
        let categories = try await sut.execute()

        // Then
        XCTAssertTrue(categories.isEmpty)
    }

    func testExecuteReturnsCategoriesWithSubcategories() async throws {
        // Given
        let parent = SpendingCategory(id: "parent-1", name: "Food")
        let subcategory1 = SpendingCategory(id: "sub-1", name: "Groceries", parentCategoryId: "parent-1")
        let subcategory2 = SpendingCategory(id: "sub-2", name: "Restaurants", parentCategoryId: "parent-1")
        mockRepository.categories = [parent, subcategory1, subcategory2]

        // When
        let categories = try await sut.execute()

        // Then
        XCTAssertEqual(categories.count, 3)
        XCTAssertTrue(categories.contains { $0.id == "parent-1" && $0.isTopLevel })
        XCTAssertTrue(categories.contains { $0.id == "sub-1" && $0.isSubcategory })
        XCTAssertTrue(categories.contains { $0.id == "sub-2" && $0.isSubcategory })
    }

    // MARK: - Error Cases

    func testExecuteThrowsErrorWhenRepositoryFails() async {
        // Given
        mockRepository.shouldThrowError = true
        mockRepository.error = NSError(domain: "TestError", code: 1, userInfo: nil)

        // When/Then
        do {
            _ = try await sut.execute()
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertNotNil(error)
        }
    }
}
