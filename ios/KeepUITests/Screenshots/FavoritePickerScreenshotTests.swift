import CoreUI
import XCTest

/// The favorite picker opened by the star on Add Transaction. States match the Penpot boards
/// "Favorite Picker / {Light|Dark}", "— Search" and "— Empty" on page "Add Transaction".
final class FavoritePickerScreenshotTests: BaseScreenshotTest {
    // MARK: - Public Methods

    func test_default() {
        openPicker(fixture: Constants.fixture)
        _ = waitFor(UITestIdentifiers.Transactions.favoriteRow(id: Constants.coffeeId))
        capture("Default")
    }

    func test_search() {
        openPicker(fixture: Constants.fixture)
        waitFor(UITestIdentifiers.Transactions.favoriteSearchField).typeText(Constants.newName)
        _ = waitFor(UITestIdentifiers.Transactions.favoriteAddButton)
        capture("Search")
    }

    func test_empty() {
        openPicker(fixture: nil)
        _ = waitFor(UITestIdentifiers.Transactions.favoritePickerEmptyState)
        capture("Empty")
    }
}

// MARK: - Private Methods

private extension FavoritePickerScreenshotTests {
    func openPicker(fixture: String?) {
        launch(fixture: fixture)
        if fixture != nil {
            // Fixture data arrives after launch-time hydration: wait for it on Home.
            tapTab(UITestIdentifiers.TabBar.home)
            _ = waitFor(UITestIdentifiers.Home.favorite(name: Constants.coffee), timeout: Constants.fixtureTimeout)
        }
        tapAddTab()
        tapElement(UITestIdentifiers.Transactions.favoriteButton)
        _ = waitFor(UITestIdentifiers.Transactions.favoriteSearchField)
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "favorites"
    static let coffee = "Coffee"
    static let coffeeId = "fixture-favorites-coffee"
    static let newName = "Taxi"
    static let fixtureTimeout: TimeInterval = 15
}
