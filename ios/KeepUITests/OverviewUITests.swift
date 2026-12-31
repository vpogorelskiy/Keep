import CoreUI
import XCTest

final class OverviewUITests: BaseUITest {
    override var launchFixture: String? {
        if Self.transactionsFixtureTests.contains(testMethodName) { return UITestFixture.transactions }
        return Self.overviewFixtureTests.contains(testMethodName) ? UITestFixture.overview : nil
    }

    func testDateSwitcherVisible() {
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.dateSwitcher).exists)
    }

    func testEmptyStateShowsWhenNoTransactions() {
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.typePicker).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.emptyState).exists)
    }

    // MARK: - Overview type (expenses / income)

    func testSwitchingOverviewTypeUpdatesVisibleCategories() {
        tapTab(UITestIdentifiers.TabBar.overview)
        selectOverviewType(income: false)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.categoryRow(name: UITestFixtureData.foodCategory)).exists)
        XCTAssertFalse(element(UITestIdentifiers.Overview.categoryRow(name: UITestFixtureData.salaryCategory)).waitForExistence(timeout: 1))

        selectOverviewType(income: true)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.categoryRow(name: UITestFixtureData.salaryCategory)).exists)
        XCTAssertFalse(element(UITestIdentifiers.Overview.categoryRow(name: UITestFixtureData.foodCategory)).waitForExistence(timeout: 1))
    }

    // MARK: - Category drill-down (fixture "overview")

    func testTransactionInPushedCategoryListOpensForEditing() {
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"), timeout: 15)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.donutChart).exists)
        tapElement(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"))
        tapElement(UITestIdentifiers.Overview.categoryRow(name: "Groceries"))
        tapElement(UITestIdentifiers.Transactions.row(amount: "310.4"))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).exists, "Tapping a transaction opens it, as on the Transactions tab")
    }

    func testParentBreakdownShowsNoSubcategoryRowWithTheParentsOwnTransactions() {
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"), timeout: 15)
        tapElement(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"))
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.categoryRow(name: "Groceries")).exists)
        tapElement(UITestIdentifiers.Overview.noSubcategoryRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "92.2")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Transactions.row(amount: "310.4")).waitForExistence(timeout: 1))
    }

    func testShowAllTransactionsListsTheParentAndItsSubcategories() {
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"), timeout: 15)
        tapElement(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"))
        // The card sits below the donut, under the tab bar until scrolled.
        _ = waitFor(UITestIdentifiers.Overview.showAllTransactions)
        revealElement(UITestIdentifiers.Overview.showAllTransactions, in: UITestIdentifiers.Overview.list)
        tapElement(UITestIdentifiers.Overview.showAllTransactions)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "92.2")).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "310.4")).exists)
        XCTAssertFalse(element(UITestIdentifiers.Transactions.row(amount: "40")).waitForExistence(timeout: 1), "Other categories stay out")
    }

    func testParentWithOnlyOwnSpendingOpensItsTransactionsDirectly() {
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: "Housing"), timeout: 15)
        tapElement(UITestIdentifiers.Overview.categoryRow(name: "Housing"))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "120")).exists)
    }

    // MARK: - Donut slice selection (fixture "overview": Food & Drink 80%, Housing 15%, Transport 5%)

    func testTappingASliceShowsItInTheCenterAndMovesItsRowToTheTop() {
        openOverviewWithDonut()

        tapDonutSlice(UITestIdentifiers.Overview.donutSlice(name: "Housing"))

        assertDonutCenter(label: "Housing", valueContains: "15%")
        XCTAssertTrue(waitUntil { self.isRow("Housing", above: "Food & Drink") }, "The selected category leads the list")
        XCTAssertTrue(waitForButton(UITestIdentifiers.Overview.donutSlice(name: "Housing")).isSelected)
    }

    func testTappingTheSelectedSliceAgainRestoresTheTotal() {
        openOverviewWithDonut()
        tapDonutSlice(UITestIdentifiers.Overview.donutSlice(name: "Housing"))
        assertDonutCenter(label: "Housing", valueContains: "15%")

        tapDonutSlice(UITestIdentifiers.Overview.donutSlice(name: "Housing"))

        assertDonutCenter(label: "Total", valueContains: "802.30")
        XCTAssertTrue(waitUntil { self.isRow("Food & Drink", above: "Housing") }, "The original order is back")
    }

    func testTappingAnotherSliceMovesTheSelection() {
        openOverviewWithDonut()
        tapDonutSlice(UITestIdentifiers.Overview.donutSlice(name: "Housing"))
        assertDonutCenter(label: "Housing", valueContains: "15%")

        tapDonutSlice(UITestIdentifiers.Overview.donutSlice(name: "Transport"))

        assertDonutCenter(label: "Transport", valueContains: "5%")
        XCTAssertTrue(waitUntil { self.isRow("Transport", above: "Food & Drink") })
        XCTAssertTrue(waitUntil { self.isRow("Food & Drink", above: "Housing") }, "Housing is back in its place")
    }

    func testSelectingASliceWorksInIncomeMode() {
        tapTab(UITestIdentifiers.TabBar.overview)
        selectOverviewType(income: true)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: UITestFixtureData.salaryCategory), timeout: 15)

        tapDonutSlice(UITestIdentifiers.Overview.donutSlice(name: UITestFixtureData.salaryCategory))

        assertDonutCenter(label: UITestFixtureData.salaryCategory, valueContains: "100%")
    }

    // MARK: - Period switcher

    func testPeriodMenuSwitchesToWeek() {
        tapTab(UITestIdentifiers.TabBar.overview)
        let title = waitFor(UITestIdentifiers.Overview.dateSwitcherTitle)
        let monthTitle = title.label
        title.tap()
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Week"))
        let changed = NSPredicate(format: "label != %@", monthTitle)
        expectation(for: changed, evaluatedWith: title)
        waitForExpectations(timeout: BaseUITest.loadedMachineTimeout)
        XCTAssertTrue(title.label.hasPrefix("from "), "Week title reads as a range: \(title.label)")
    }

    func testPeriodMenuOffersWeekToAllTimeWithoutDay() {
        tapTab(UITestIdentifiers.TabBar.overview)
        tapElement(UITestIdentifiers.Overview.dateSwitcherTitle)
        for period in ["Week", "Month", "Year", "Custom", "AllTime"] {
            XCTAssertTrue(waitFor(UITestIdentifiers.PeriodSwitcher.option(period)).exists, "\(period) in the menu")
        }
        XCTAssertFalse(element(UITestIdentifiers.PeriodSwitcher.option("Day")).exists, "Overview has no Day")
    }

    func testAllTimeRemovesTheArrows() {
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.dateSwitcherPrevious)
        tapElement(UITestIdentifiers.Overview.dateSwitcherTitle)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("AllTime"))

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Overview.dateSwitcherPrevious))
        XCTAssertFalse(element(UITestIdentifiers.Overview.dateSwitcherNext).exists)
    }

    // MARK: - Chart mode

    func testChartModeToggleSwitchesToLineChartAndIsRemembered() {
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.typePicker).exists)

        tapElement(UITestIdentifiers.Overview.chartModeToggle)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.lineChart).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.trendsList).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Overview.typePicker), "No Expenses / Income switch in line view")

        relaunchKeepingData()
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.lineChart).exists, "The chosen view is remembered")

        tapElement(UITestIdentifiers.Overview.chartModeToggle)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.typePicker).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Overview.lineChart))
    }

    func testTrendsRowTogglesItsLine() {
        tapTab(UITestIdentifiers.TabBar.overview)
        tapElement(UITestIdentifiers.Overview.chartModeToggle)
        let balance = waitForButton(UITestIdentifiers.Overview.trendToggle(line: "balance"))
        XCTAssertTrue(balance.isSelected)

        balance.tap()
        expectation(for: NSPredicate(format: "isSelected == false"), evaluatedWith: balance)
        waitForExpectations(timeout: 5)

        balance.tap()
        expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: balance)
        waitForExpectations(timeout: 5)
    }
}

// MARK: - Private Methods

private extension OverviewUITests {
    static let transactionsFixtureTests: Set<String> = [
        "testSwitchingOverviewTypeUpdatesVisibleCategories",
        "testSelectingASliceWorksInIncomeMode"
    ]

    static let overviewFixtureTests: Set<String> = [
        "testTappingASliceShowsItInTheCenterAndMovesItsRowToTheTop",
        "testTappingTheSelectedSliceAgainRestoresTheTotal",
        "testTappingAnotherSliceMovesTheSelection",
        "testTransactionInPushedCategoryListOpensForEditing",
        "testParentBreakdownShowsNoSubcategoryRowWithTheParentsOwnTransactions",
        "testShowAllTransactionsListsTheParentAndItsSubcategories",
        "testParentWithOnlyOwnSpendingOpensItsTransactionsDirectly"
    ]

    func openOverviewWithDonut() {
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: "Food & Drink"), timeout: 15)
        assertDonutCenter(label: "Total", valueContains: "802.30")
    }

    /// A slice button's tap lands on its accessibility activation point, in the middle of the ring sector
    /// (the frame's center would be the donut's hole).
    func tapDonutSlice(_ identifier: String) {
        waitForButton(identifier).tap()
    }

    func assertDonutCenter(
        label: String,
        valueContains value: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let center = waitFor(UITestIdentifiers.Overview.donutCenter)
        let matches = waitUntil {
            center.label == label && ((center.value as? String)?.contains(value) ?? false)
        }
        XCTAssertTrue(matches, "Center reads \(center.label), \(String(describing: center.value))", file: file, line: line)
    }

    func isRow(_ upper: String, above lower: String) -> Bool {
        let upperFrame = waitFor(UITestIdentifiers.Overview.categoryRow(name: upper)).frame
        let lowerFrame = waitFor(UITestIdentifiers.Overview.categoryRow(name: lower)).frame
        return upperFrame.minY < lowerFrame.minY
    }
}
