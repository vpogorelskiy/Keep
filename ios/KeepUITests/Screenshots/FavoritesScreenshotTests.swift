import CoreUI
import XCTest

/// Favorites screen, pushed from Home › All favorites. Grid and List compare with the Penpot
/// boards "Favorites / {Light|Dark}" and "Favorites / {Light|Dark} — List"; Home's empty state is in
/// `HomeScreenshotTests`. Data comes from the `favorites` fixture: the mockup's eight
/// favorites plus an income one (Salary), which the mockup doesn't show.
final class FavoritesScreenshotTests: BaseScreenshotTest {
    // MARK: - Public Methods

    func test_grid() {
        openPopulatedFavorites()
        capture("Grid")
    }

    func test_list() {
        openPopulatedFavorites()
        chooseFavoritesMenuItem(.list, until: UITestIdentifiers.Favorites.list)
        capture("List")
    }

    func test_editing() {
        openPopulatedFavorites()
        chooseFavoritesMenuItem(.edit, until: UITestIdentifiers.Favorites.deleteButton(name: "Coffee"))
        capture("Editing")
    }

    func test_addFavorite() {
        openPopulatedFavorites()
        tapElement(UITestIdentifiers.Favorites.newFavorite)
        _ = waitFor(UITestIdentifiers.Favorites.amountValue)
        capture("Add Favorite")
    }

    func test_editFavorite() {
        openFavoriteForEditing("Coffee")
        capture("Edit Favorite")
    }

    func test_editFavoriteTransfer() {
        openFavoriteForEditing("Savings")
        _ = waitFor(UITestIdentifiers.Favorites.toAccountRow)
        capture("Edit Favorite — Transfer")
    }
}

// MARK: - Private Methods

private extension FavoritesScreenshotTests {
    func openPopulatedFavorites() {
        launch(fixture: "favorites")
        tapTab(UITestIdentifiers.TabBar.home)
        // Fixture data arrives after launch-time hydration: give the first wait a longer timeout.
        _ = waitFor(UITestIdentifiers.Home.favorite(name: "Savings"), timeout: 15)
        openAllFavorites()
        _ = waitFor(UITestIdentifiers.Favorites.row(name: "Savings"))
    }

    func openFavoriteForEditing(_ name: String) {
        openPopulatedFavorites()
        chooseFavoritesMenuItem(.edit, until: UITestIdentifiers.Favorites.doneButton)
        tapElement(UITestIdentifiers.Favorites.row(name: name))
        _ = waitFor(UITestIdentifiers.Favorites.deleteFavoriteButton)
    }
}
