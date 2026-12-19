import CoreUI
import XCTest

final class FavoriteFormUITests: BaseUITest {
    override var launchFixture: String? {
        testMethodName == "testAddFavoritePrefillsFromTransaction" ? UITestFixture.transactions : UITestFixture.base
    }

    func testAddFavoriteFromNewFavoriteTile() {
        tapElement(UITestIdentifiers.Home.newFavorite)
        let descriptionField = waitFor(UITestIdentifiers.Favorites.descriptionField)
        descriptionField.tap()
        descriptionField.typeText("New Tile Favorite")
        selectCategoryInForm(
            categoryName: UITestFixtureData.foodCategory,
            categoryRowIdentifier: UITestIdentifiers.Favorites.categoryRow
        )
        tapElement(UITestIdentifiers.Favorites.saveButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Home.favorite(name: "New Tile Favorite")).exists)
    }

    func testAddFavoritePrefillsFromTransaction() {
        let rowIdentifier = UITestIdentifiers.Transactions.row(amount: "55")
        _ = waitFor(rowIdentifier)
        // Swipe the containing cell (full width). `waitFor` resolves `.firstMatch`, which
        // for a compound row is the small category icon — swiping that is interpreted as a
        // tap and opens the edit form instead of revealing the swipe actions.
        let cell = app.collectionViews.cells.containing(.any, identifier: rowIdentifier).firstMatch
        cell.swipeRight()
        // The swipe action is on the list cell, not a descendant of the row element, so
        // query it app-wide by its accessibility identifier.
        let favoriteAction = app.buttons[UITestIdentifiers.Transactions.swipeFavorite]
        XCTAssertTrue(favoriteAction.waitForExistence(timeout: 3))
        favoriteAction.tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.amountValue).label.contains("55"))
        assertNavigationBarTitle("New Favorite")
    }

    func testDeleteFromEditForm() {
        openAllFavorites()
        chooseFavoritesMenuItem(.edit, until: UITestIdentifiers.Favorites.doneButton)
        tapElement(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite))
        assertNavigationBarTitle("Edit Favorite")

        tapElement(UITestIdentifiers.Favorites.deleteFavoriteButton)
        // The trash button has the same label; the dialog's button is the other one.
        let confirm = app.buttons.matching(NSPredicate(
            format: "label == %@ AND identifier != %@",
            Constants.deleteFavorite,
            UITestIdentifiers.Favorites.deleteFavoriteButton
        )).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.tap()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite)))
    }

    func testCategoryPickerRoundTrip() {
        tapElement(UITestIdentifiers.Home.newFavorite)
        selectCategoryInForm(
            categoryName: UITestFixtureData.billsCategory,
            categoryRowIdentifier: UITestIdentifiers.Favorites.categoryRow
        )
        XCTAssertTrue(element(UITestIdentifiers.Favorites.categoryRow).exists)
    }

    func testAccountPickerRoundTrip() {
        tapElement(UITestIdentifiers.Home.newFavorite)
        selectAccountInForm(
            accountName: UITestFixtureData.savingsAccount,
            accountRowIdentifier: UITestIdentifiers.Favorites.accountRow
        )
        XCTAssertTrue(element(UITestIdentifiers.Favorites.accountRow).exists)
    }
}

// MARK: - Constants

private enum Constants {
    /// English UI strings (UI tests run with `-AppleLanguages (en)`).
    static let deleteFavorite = "Delete Favorite"
}
