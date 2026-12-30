import CoreDomain
import XCTest
@testable import Favorites

/// Home's Favorites section: up to 9 tiles in order, a New Favorite tile while there is
/// room, "All favorites" whenever there is a favorite, and only the add row without favorites.
final class HomeFavoritesGridTests: XCTestCase {
    func testWithoutFavoritesOnlyTheAddRowShows() {
        let grid = HomeFavoritesGrid(favorites: [])
        XCTAssertTrue(grid.isEmpty)
        XCTAssertTrue(grid.favorites.isEmpty)
        XCTAssertFalse(grid.showsNewFavoriteTile)
        XCTAssertFalse(grid.showsAllFavorites)
    }

    func testFewerThanNineShowAllInOrderWithTheNewFavoriteTile() {
        let favorites = makeFavorites(count: 5)
        let grid = HomeFavoritesGrid(favorites: favorites)
        XCTAssertFalse(grid.isEmpty)
        XCTAssertEqual(grid.favorites.map(\.id), favorites.map(\.id))
        XCTAssertTrue(grid.showsNewFavoriteTile)
        XCTAssertTrue(grid.showsAllFavorites)
    }

    func testOneFavoriteStillOffersAllFavorites() {
        let grid = HomeFavoritesGrid(favorites: makeFavorites(count: 1))
        XCTAssertTrue(grid.showsAllFavorites, "the Favorites screen is where favorites are edited")
        XCTAssertTrue(grid.showsNewFavoriteTile)
    }

    func testNineFillTheGridWithoutTheNewFavoriteTile() {
        let favorites = makeFavorites(count: 9)
        let grid = HomeFavoritesGrid(favorites: favorites)
        XCTAssertEqual(grid.favorites.map(\.id), favorites.map(\.id))
        XCTAssertFalse(grid.showsNewFavoriteTile)
        XCTAssertTrue(grid.showsAllFavorites)
    }

    func testMoreThanNineShowTheFirstNine() {
        let favorites = makeFavorites(count: 12)
        let grid = HomeFavoritesGrid(favorites: favorites)
        XCTAssertEqual(grid.favorites.map(\.id), favorites.prefix(9).map(\.id))
        XCTAssertFalse(grid.showsNewFavoriteTile)
        XCTAssertTrue(grid.showsAllFavorites)
    }
}

// MARK: - Private Methods

private extension HomeFavoritesGridTests {
    func makeFavorites(count: Int) -> [Favorite] {
        (0..<count).map { Favorite(id: "fav-\($0)", accountId: "acc-1", description: "Favorite \($0)", order: $0) }
    }
}
