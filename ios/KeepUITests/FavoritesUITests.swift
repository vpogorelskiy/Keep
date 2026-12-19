import CoreUI
import XCTest

final class FavoritesUITests: BaseUITest {
    // The Favorites screen is pushed from Home › All favorites; Home's own grid and its empty
    // state are in `HomeUITests`.
    override var launchFixture: String? {
        Self.favoritesFixtureTests.contains(testMethodName) ? UITestFixture.favorites : UITestFixture.base
    }

    func testNewFavoriteTileOpensAddFavorite() {
        openAllFavorites()
        tapElement(UITestIdentifiers.Favorites.newFavorite)
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.descriptionField).exists)
        assertNavigationBarTitle("New Favorite")
    }

    func testNewFavoriteRowInListOpensAddFavorite() {
        openAllFavorites()
        openListLayout()
        tapElement(UITestIdentifiers.Favorites.newFavorite)
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.descriptionField).exists)
        assertNavigationBarTitle("New Favorite")
    }

    func testFavoriteWithoutAmountShowsAnyAmount() {
        openFixtureFavorites()
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.row(name: "Groceries")).label.contains(Constants.anyAmount))
        XCTAssertFalse(element(UITestIdentifiers.Favorites.row(name: "Coffee")).label.contains(Constants.anyAmount))

        openListLayout()
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.row(name: "Groceries")).label.contains(Constants.anyAmount))
    }

    func testAnyAmountFavoriteOpensAddTransactionWithEmptyAmount() {
        openFixtureFavorites()
        tapElement(UITestIdentifiers.Favorites.row(name: "Groceries"))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).label.hasPrefix("0"))
    }

    func testFavoriteWithAmountPrefillsAddTransaction() {
        openFixtureFavorites()
        tapElement(UITestIdentifiers.Favorites.row(name: "Coffee"))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).label.contains("4.5"))
    }

    func testLayoutChoiceSurvivesRelaunch() {
        openAllFavorites()
        openListLayout()

        relaunchKeepingData()
        openAllFavorites()

        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.list).exists)
    }

    func testEditModeTapOpensEditFavorite() {
        openAllFavorites()
        enterEditMode()
        tapElement(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite))
        XCTAssertEqual(waitFor(UITestIdentifiers.Favorites.descriptionField).value as? String, UITestFixtureData.favorite)
        assertNavigationBarTitle("Edit Favorite")
    }

    func testEditModeToggle() {
        openAllFavorites()
        enterEditMode()
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.doneButton).exists)
        tapElement(UITestIdentifiers.Favorites.doneButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.moreButton).exists)
    }

    func testDeletingLastFavoriteExitsEditMode() {
        openAllFavorites()
        enterEditMode()
        tapElement(UITestIdentifiers.Favorites.deleteButton(name: UITestFixtureData.favorite))

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite)))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Favorites.doneButton))
        XCTAssertTrue(element(UITestIdentifiers.Favorites.moreButton).exists)
        // Back to the normal empty state: New Favorite opens the form.
        tapElement(UITestIdentifiers.Favorites.newFavorite)
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.descriptionField).exists)
    }

    func testDeletingOneOfSeveralFavoritesKeepsEditMode() {
        openFixtureFavorites()
        enterEditMode()
        tapElement(UITestIdentifiers.Favorites.deleteButton(name: "Coffee"))

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Favorites.row(name: "Coffee")))
        XCTAssertTrue(element(UITestIdentifiers.Favorites.doneButton).exists)
        XCTAssertTrue(element(UITestIdentifiers.Favorites.deleteButton(name: "Lunch")).exists)
    }

    func testFavoriteCellNormalModeOpensAddTransactionPrefilled() {
        openAllFavorites()
        tapElement(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).exists)
    }

    // MARK: - Grid / List

    func testGridAndListShowTheSameFavorites() {
        openAllFavorites()
        XCTAssertFalse(element(UITestIdentifiers.Favorites.list).exists, "Grid is the default layout")

        openListLayout()
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite)).exists)
        XCTAssertTrue(element(UITestIdentifiers.Favorites.newFavorite).exists)

        chooseFavoritesMenuItem(.grid, until: UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Favorites.list))
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite)).exists)
        XCTAssertTrue(element(UITestIdentifiers.Favorites.newFavorite).exists)
    }

    func testListEditModeTapOpensEditFavorite() {
        openFixtureFavorites()
        openListLayout()
        enterEditMode()
        tapElement(UITestIdentifiers.Favorites.row(name: "Coffee"))
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.descriptionField).exists)
        assertNavigationBarTitle("Edit Favorite")
    }

    func testListRowOpensAddTransactionPrefilled() {
        openAllFavorites()
        openListLayout()
        tapElement(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).exists)
    }

    func testSwipeDeleteInListRemovesFavorite() {
        openAllFavorites()
        openListLayout()
        let row = waitFor(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite))
        row.swipeLeft()
        let deleteButton = app.buttons["Delete"].firstMatch
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 3))
        deleteButton.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Favorites.row(name: UITestFixtureData.favorite)))
    }

    // MARK: - Favorites saved with a transaction (ADR 0066)

    /// A Home tap fills the form but doesn't select the favorite, so saving leaves it as it was.
    func testSavingFromAnyAmountFavoriteKeepsItWithoutAmount() {
        tapTab(UITestIdentifiers.TabBar.home)
        // Fixture data arrives after launch-time hydration: the first wait gets a longer timeout.
        _ = waitFor(UITestIdentifiers.Home.favorite(name: "Groceries"), timeout: Constants.fixtureTimeout)
        tapElement(UITestIdentifiers.Home.favorite(name: "Groceries"))
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount)
        enterAmountOnKeypad("10")
        tapElement(UITestIdentifiers.Transactions.saveButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.fromAmount))

        openAllFavorites()
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.row(name: "Groceries")).label.contains(Constants.anyAmount))
    }

    func testSavingWithANewFavoriteNameCreatesFavorite() {
        addTransaction(named: "Taxi")
        tapTab(UITestIdentifiers.TabBar.home)
        XCTAssertTrue(waitFor(UITestIdentifiers.Home.favorite(name: "Taxi")).exists)
    }

    func testFavoritePickerInTransactionFormListsFavorites() {
        openAddTransactionForm()
        tapElement(UITestIdentifiers.Transactions.favoriteButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.favoriteSearchField).exists)
        XCTAssertTrue(app.staticTexts[UITestFixtureData.favorite].waitForExistence(timeout: 5))
    }
}

// MARK: - Helpers

private extension FavoritesUITests {
    static let favoritesFixtureTests: Set<String> = [
        "testSavingFromAnyAmountFavoriteKeepsItWithoutAmount",
        "testFavoriteWithoutAmountShowsAnyAmount",
        "testAnyAmountFavoriteOpensAddTransactionWithEmptyAmount",
        "testFavoriteWithAmountPrefillsAddTransaction",
        "testDeletingOneOfSeveralFavoritesKeepsEditMode",
        "testListEditModeTapOpensEditFavorite"
    ]

    func openListLayout() {
        chooseFavoritesMenuItem(.list, until: UITestIdentifiers.Favorites.list)
    }

    /// "…" → Edit.
    func enterEditMode() {
        chooseFavoritesMenuItem(.edit, until: UITestIdentifiers.Favorites.doneButton)
    }

    /// Opens the Favorites screen with the `favorites` fixture (Coffee $4.50, Groceries without an
    /// amount, Lunch, …).
    func openFixtureFavorites() {
        tapTab(UITestIdentifiers.TabBar.home)
        // Fixture data arrives after launch-time hydration: the first wait gets a longer timeout.
        _ = waitFor(UITestIdentifiers.Home.favorite(name: "Coffee"), timeout: Constants.fixtureTimeout)
        openAllFavorites()
        _ = waitFor(UITestIdentifiers.Favorites.row(name: "Coffee"))
    }

    /// Saves a transaction with a new favorite name entered through the form's favorite picker,
    /// which creates a favorite with that name.
    func addTransaction(named name: String, amount: String = "10") {
        openAddTransactionForm()
        enterAmountOnKeypad(amount)
        tapElement(UITestIdentifiers.Transactions.favoriteButton)
        let searchField = waitFor(UITestIdentifiers.Transactions.favoriteSearchField)
        searchField.typeText(name + "\n")
        tapElement(UITestIdentifiers.Transactions.saveButton)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: amount))
        // The list row appears while the sheet is still animating away; a tap on the add tab
        // during that animation is dropped.
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.fromAmount))
    }
}

// MARK: - Constants

private enum Constants {
    static let fixtureTimeout: TimeInterval = 15
    /// `Strings.Favorites.anyAmount` in English (UI tests run with `-AppleLanguages (en)`).
    static let anyAmount = "Any amount"
}
