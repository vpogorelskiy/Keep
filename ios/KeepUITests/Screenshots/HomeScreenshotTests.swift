import CoreUI
import XCTest

/// Home tab. State names follow the Penpot boards on page "Home"; Over Plan has no fixture
/// and is covered by `HomeMonthCardStateBuilderTests`.
final class HomeScreenshotTests: BaseScreenshotTest {
    func test_default() {
        openHome(fixture: UITestFixture.home)
        capture("Default")
    }

    func test_noPlan() {
        // Three favorites and this month's transactions, no plan.
        openHome(fixture: UITestFixture.demo)
        _ = waitFor(UITestIdentifiers.Home.planYourMonthButton)
        capture("No Plan")
    }

    func test_empty() {
        openHome(fixture: nil)
        _ = waitFor(UITestIdentifiers.Home.addFirstFavorite)
        capture("Empty")
    }
}

// MARK: - Private Methods

private extension HomeScreenshotTests {
    /// Waits until all three sections are drawn: This month and Balance appear once loaded.
    func openHome(fixture: String?) {
        launch(fixture: fixture)
        tapTab(UITestIdentifiers.TabBar.home)
        _ = waitFor(UITestIdentifiers.Home.monthCard, timeout: 15)
        _ = waitFor(UITestIdentifiers.Home.balanceCard, timeout: 15)
        if fixture != nil {
            _ = waitFor(UITestIdentifiers.Home.allFavoritesButton, timeout: 15)
        }
    }
}
