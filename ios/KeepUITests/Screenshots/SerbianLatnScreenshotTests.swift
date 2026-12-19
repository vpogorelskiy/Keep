import CoreUI
import XCTest

/// The main screens with the app running in Serbian (Latin), to check that every string of the
/// `sr-Latn` catalogs shows up. The other suites run in English.
final class SerbianLatnScreenshotTests: BaseScreenshotTest {
    func test_home() {
        launchSerbian(fixture: UITestFixture.home)
        tapTab(UITestIdentifiers.TabBar.home)
        _ = waitFor(UITestIdentifiers.Home.monthCard, timeout: 15)
        _ = waitFor(UITestIdentifiers.Home.balanceCard, timeout: 15)
        capture("Home")
    }

    func test_transactions() {
        launchSerbian(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.transactions)
        capture("Transactions")
    }

    func test_overview() {
        launchSerbian(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        _ = waitFor(UITestIdentifiers.Overview.list)
        capture("Overview")
    }

    func test_budget() {
        launchSerbian(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.budget)
        capture("Budget")
    }

    func test_donation() {
        launchSerbian()
        openSettingsDestination(UITestIdentifiers.Settings.supportAppRow)
        _ = waitFor(UITestIdentifiers.Donation.root, timeout: 10)
        capture("Donation")
    }

    // MARK: - Constants

    private enum Constants {
        static let languages = "(sr-Latn)"
        static let locale = "sr_Latn_RS"
    }
}

// MARK: - Private Methods

private extension SerbianLatnScreenshotTests {
    func launchSerbian(fixture: String? = nil) {
        launch(fixture: fixture, languages: Constants.languages, locale: Constants.locale)
    }
}
