import CoreUI
import XCTest

/// Overview tab. State names follow the Penpot boards on page "Overview".
final class OverviewScreenshotTests: BaseScreenshotTest {
    func test_default() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        _ = waitFor(UITestIdentifiers.Overview.list)
        capture("Default")
    }

    /// The one-time support card under the period switcher.
    func test_supportCard() {
        launch(fixture: "demo", extraArguments: [AppLaunchArguments.supportCard])
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.SupportCard.root, timeout: 15)
        _ = waitFor(UITestIdentifiers.Overview.donutChart)
        capture("Support Card")
    }

    /// A parent category's breakdown with the "No subcategory" row and "Show all transactions".
    func test_subcategories() {
        launch(fixture: "overview")
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"), timeout: 15)
        tapElement(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"))
        _ = waitFor(UITestIdentifiers.Overview.noSubcategoryRow)
        _ = waitFor(UITestIdentifiers.Overview.showAllTransactions)
        capture("Subcategories")
    }

    /// A tapped slice: the others shrink, the center shows Housing's name, amount and share,
    /// and its row leads the list, drawn bigger.
    func test_selectedSlice() {
        launch(fixture: UITestFixture.overview)
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"), timeout: 15)
        // The slice button's tap lands on its activation point, in the middle of the ring sector.
        waitForButton(UITestIdentifiers.Overview.donutSlice(name: "Housing")).tap()
        let center = waitFor(UITestIdentifiers.Overview.donutCenter)
        XCTAssertTrue(waitUntil { center.label == "Housing" })
        capture("Selected Slice")
    }

    /// The donut's "Total" caption and amounts in Russian.
    func test_russian() {
        launch(fixture: UITestFixture.overview, languages: Constants.russianLanguages, locale: Constants.russianLocale)
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        capture("Russian")
    }

    /// A total too wide for the hole at the largest text size: the locale's compact form ("$1.2M").
    func test_largeTotalLargestText() {
        launch(fixture: Constants.largeTotalFixture, extraArguments: Constants.largestTextArguments)
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        capture("Large Total, Largest Text")
    }

    /// The same in Russian ("1,2 млн $"), with the currency where Russian puts it.
    func test_largeTotalLargestTextRussian() {
        launch(
            fixture: Constants.largeTotalFixture,
            languages: Constants.russianLanguages,
            locale: Constants.russianLocale,
            extraArguments: Constants.largestTextArguments
        )
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        capture("Large Total, Largest Text, Russian")
    }

    func test_lineChartMonth() {
        openLineChart()
        capture("Line Chart, Month")
    }

    func test_lineChartYear() {
        openLineChart()
        tapElement(UITestIdentifiers.Overview.dateSwitcherTitle)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Year"))
        _ = waitFor(UITestIdentifiers.Overview.lineChart)
        capture("Line Chart, Year")
    }

    /// Yearly buckets and no comparison (Penpot "Overview — Line Chart, All Time").
    func test_lineChartAllTime() {
        openLineChart()
        tapElement(UITestIdentifiers.Overview.dateSwitcherTitle)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("AllTime"))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Overview.dateSwitcherPrevious))
        _ = waitFor(UITestIdentifiers.Overview.lineChart)
        capture("Line Chart, All Time")
    }

    // MARK: - Constants

    private enum Constants {
        /// One USD account with $1,234,567.89 of expenses today, for the donut's compact total.
        static let largeTotalFixture = "overview-large"
        static let russianLanguages = "(ru)"
        static let russianLocale = "ru_RU"
        static let largestTextArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
    }
}

// MARK: - Private Methods

private extension OverviewScreenshotTests {
    func openLineChart() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        tapElement(UITestIdentifiers.Overview.chartModeToggle)
        _ = waitFor(UITestIdentifiers.Overview.lineChart)
        _ = waitFor(UITestIdentifiers.Overview.trendsList)
    }
}
