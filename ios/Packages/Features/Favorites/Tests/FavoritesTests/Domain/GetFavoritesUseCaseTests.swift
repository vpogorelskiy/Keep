import CoreDomain
import FavoritesApi
import XCTest
@testable import Favorites

final class GetFavoritesUseCaseTests: XCTestCase {
    var sut: GetFavoritesUseCaseImpl!
    var mockRepository: MockFavoriteRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockFavoriteRepository()
        sut = GetFavoritesUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    func testExecuteReturnsAllFavorites() async throws {
        // Given
        mockRepository.favorites = [
            Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1", order: 0),
            Favorite(id: "fav-2", accountId: "acc-2", categoryId: "cat-2", order: 1)
        ]

        // When
        let result = try await sut.execute()

        // Then
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result[0].id, "fav-1")
        XCTAssertEqual(result[1].id, "fav-2")
    }

    func testExecuteReturnsEmptyArrayWhenNoFavorites() async throws {
        // Given
        mockRepository.favorites = []

        // When
        let result = try await sut.execute()

        // Then
        XCTAssertTrue(result.isEmpty)
    }

    func testExecuteReturnsFavoritesSortedByOrder() async throws {
        // Given
        mockRepository.favorites = [
            Favorite(id: "fav-2", accountId: "acc-1", categoryId: "cat-1", order: 2),
            Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-2", order: 0),
            Favorite(id: "fav-3", accountId: "acc-1", categoryId: "cat-3", order: 1)
        ]

        // When
        let result = try await sut.execute()

        // Then
        XCTAssertEqual(result[0].id, "fav-1")
        XCTAssertEqual(result[1].id, "fav-3")
        XCTAssertEqual(result[2].id, "fav-2")
    }
}
