import CoreDomain
import FavoritesApi
import XCTest
@testable import Favorites

final class DeleteFavoriteUseCaseTests: XCTestCase {
    var sut: DeleteFavoriteUseCaseImpl!
    var mockRepository: MockFavoriteRepository!

    override func setUp() {
        super.setUp()
        mockRepository = MockFavoriteRepository()
        sut = DeleteFavoriteUseCaseImpl(repository: mockRepository)
    }

    override func tearDown() {
        sut = nil
        mockRepository = nil
        super.tearDown()
    }

    func testExecuteDeletesFavorite() async throws {
        // Given
        mockRepository.favorites = [
            Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1", order: 0)
        ]

        // When
        try await sut.execute(id: "fav-1")

        // Then
        XCTAssertEqual(mockRepository.deletedIds, ["fav-1"])
        XCTAssertTrue(mockRepository.favorites.isEmpty)
    }

    func testExecuteDeletesCorrectFavorite() async throws {
        // Given
        mockRepository.favorites = [
            Favorite(id: "fav-1", accountId: "acc-1", categoryId: "cat-1", order: 0),
            Favorite(id: "fav-2", accountId: "acc-2", categoryId: "cat-2", order: 1)
        ]

        // When
        try await sut.execute(id: "fav-1")

        // Then
        XCTAssertEqual(mockRepository.favorites.count, 1)
        XCTAssertEqual(mockRepository.favorites.first?.id, "fav-2")
    }
}
