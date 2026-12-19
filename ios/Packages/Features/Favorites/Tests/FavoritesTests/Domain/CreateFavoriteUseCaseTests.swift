import CoreDomain
import FavoritesApi
import XCTest
@testable import Favorites

final class CreateFavoriteUseCaseTests: XCTestCase {
    var sut: CreateFavoriteUseCaseImpl!
    var mockRepository: MockFavoriteRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockFavoriteRepository()
        sut = CreateFavoriteUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    // MARK: - Success Cases

    func testExecuteCreatesFavorite() async throws {
        // Given
        let favorite = Favorite(
            id: "fav-1",
            type: .expense,
            amount: 50.0,
            accountId: "acc-1",
            categoryId: "cat-1",
            description: "Groceries",
            order: 0
        )

        // When
        try await sut.execute(favorite: favorite)

        // Then
        XCTAssertEqual(mockRepository.createdFavorites.count, 1)
        XCTAssertEqual(mockRepository.createdFavorites.first?.id, "fav-1")
        XCTAssertEqual(mockRepository.createdFavorites.first?.description, "Groceries")
    }

    func testExecuteCreatesFavoriteWithoutAmount() async throws {
        // Given
        let favorite = Favorite(
            id: "fav-2",
            accountId: "acc-1",
            categoryId: "cat-1",
            order: 0
        )

        // When
        try await sut.execute(favorite: favorite)

        // Then
        XCTAssertEqual(mockRepository.createdFavorites.count, 1)
        XCTAssertNil(mockRepository.createdFavorites.first?.amount)
    }

    // MARK: - Validation Tests

    func testExecuteThrowsForEmptyAccountId() async {
        // Given
        let favorite = Favorite(
            id: "fav-invalid",
            accountId: "",
            categoryId: "cat-1",
            order: 0
        )

        // When/Then
        do {
            try await sut.execute(favorite: favorite)
            XCTFail("Expected error for empty account ID")
        } catch let error as FavoriteError {
            XCTAssertEqual(error, .invalidAccount)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testExecuteThrowsForEmptyCategoryId() async {
        // Given
        let favorite = Favorite(
            id: "fav-invalid",
            accountId: "acc-1",
            categoryId: nil,
            order: 0
        )

        // When/Then
        do {
            try await sut.execute(favorite: favorite)
            XCTFail("Expected error for empty category ID")
        } catch let error as FavoriteError {
            XCTAssertEqual(error, .invalidCategory)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
