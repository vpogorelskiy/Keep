import CoreUI
import XCTest

/// The Home tab (ADR 0048): Favorites, This month and Balance, and where each one leads.
final class HomeUITests: BaseUITest {
    override var launchFixture: String? {
        if Self.emptyStoreTests.contains(testMethodName) { return nil }
        return Self.homeFixtureTests.contains(testMethodName) ? UITestFixture.home : UITestFixture.base
    }

    // MARK: - Sections (AC1)

    func testLaunchShowsTheThreeSectionsInOrder() {
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.home].isSelected)
        let favorites = waitFor(UITestIdentifiers.Home.favoritesSection)
        let month = waitFor(UITestIdentifiers.Home.monthSection)
        let balance = waitFor(UITestIdentifiers.Home.balanceSection)
        XCTAssertLessThan(favorites.frame.minY, month.frame.minY)
        XCTAssertLessThan(month.frame.minY, balance.frame.minY)
    }

    // MARK: - Favorites (AC2)

    func testWithoutFavoritesTheAddRowOpensAddFavorite() {
        XCTAssertFalse(element(UITestIdentifiers.Home.allFavoritesButton).exists)
        tapElement(UITestIdentifiers.Home.addFirstFavorite)
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.descriptionField).exists)
        assertNavigationBarTitle("New Favorite")
    }

    func testFewerThanNineFavoritesShowTheNewFavoriteTile() {
        XCTAssertTrue(waitFor(UITestIdentifiers.Home.favorite(name: UITestFixtureData.favorite)).exists)
        tapElement(UITestIdentifiers.Home.newFavorite)
        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.descriptionField).exists)
    }

    func testFavoriteIsTappableRightAwayAndPrefillsAddTransaction() {
        // No wait for This month or Balance: the favorites don't depend on them.
        tapElementAfterFixture(UITestIdentifiers.Home.favorite(name: Constants.coffee))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).label.contains("4.5"))
    }

    func testMoreThanNineShowNineAndAllFavoritesListsTheRest() {
        _ = waitFor(UITestIdentifiers.Home.favorite(name: Constants.coffee), timeout: Constants.fixtureTimeout)
        XCTAssertTrue(element(UITestIdentifiers.Home.favorite(name: Constants.ninth)).exists)
        XCTAssertFalse(element(UITestIdentifiers.Home.favorite(name: Constants.tenth)).exists, "only 9 fit on Home")
        XCTAssertFalse(element(UITestIdentifiers.Home.newFavorite).exists)

        tapElement(UITestIdentifiers.Home.allFavoritesButton)

        XCTAssertTrue(waitFor(UITestIdentifiers.Favorites.row(name: Constants.tenth)).exists)
        assertNavigationBarTitle("Favorites")
    }

    // MARK: - This month (AC3)

    func testThisMonthSwitchesToTheBudgetTab() {
        tapElementAfterFixture(UITestIdentifiers.Home.monthCard)
        XCTAssertTrue(waitFor(UITestIdentifiers.Budget.screen).exists)
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.budget].isSelected)
    }

    func testPlanYourMonthOpensThePlanEditor() {
        tapElement(UITestIdentifiers.Home.planYourMonthButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.BudgetEditor.summary).exists)
    }

    // MARK: - Balance (AC4)

    func testBalanceOpensAccountsWhereAnAccountIsAddedAndEdited() {
        tapElement(UITestIdentifiers.Home.balanceCard)
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.netWorthCard).exists)

        addAccount(named: Constants.newAccount)

        tapElement(UITestIdentifiers.Accounts.row(name: Constants.newAccount))
        XCTAssertEqual(waitFor(UITestIdentifiers.Accounts.nameField).value as? String, Constants.newAccount)
    }
}

// MARK: - Helpers

private extension HomeUITests {
    static let emptyStoreTests: Set<String> = [
        "testLaunchShowsTheThreeSectionsInOrder",
        "testWithoutFavoritesTheAddRowOpensAddFavorite"
    ]

    static let homeFixtureTests: Set<String> = [
        "testFavoriteIsTappableRightAwayAndPrefillsAddTransaction",
        "testMoreThanNineShowNineAndAllFavoritesListsTheRest",
        "testThisMonthSwitchesToTheBudgetTab"
    ]

    /// The `home` fixture loads after launch-time hydration: the first wait gets a longer timeout.
    func tapElementAfterFixture(_ identifier: String) {
        _ = waitFor(identifier, timeout: Constants.fixtureTimeout)
        tapElement(identifier)
    }
}

// MARK: - Constants

private enum Constants {
    static let fixtureTimeout: TimeInterval = 15
    static let coffee = "Coffee"
    /// The 9th and 10th favorites of the `home` fixture.
    static let ninth = "Salary"
    static let tenth = "Rent"
    static let newAccount = "Travel Fund"
}
