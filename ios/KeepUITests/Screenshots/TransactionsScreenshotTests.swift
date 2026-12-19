import CoreUI
import XCTest

/// The Transactions tab.
final class TransactionsScreenshotTests: BaseScreenshotTest {
    /// Drafts first (Penpot "Transactions / Light — Drafts"): recurring drafts with a fixed
    /// amount (Phone plan) and Any amount (Electricity), and Siri drafts with the spoken text (Coffee)
    /// and still interpreting (Taxi), above today's transactions.
    func test_drafts() {
        launch(fixture: Constants.fixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.fixedAmountDraft), timeout: 15)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.siriDraft))
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.anyAmountDraft))
        capture("Drafts")
    }

    /// The Custom popover under the switcher (Penpot "Transactions — Custom Period").
    func test_customPeriod() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Month"))
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Custom"))
        _ = waitFor(UITestIdentifiers.PeriodSwitcher.customPopover)
        capture("Custom Period")
    }

    /// The To calendar open inside the Custom popover.
    func test_customPeriodCalendar() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Month"))
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Custom"))
        waitFor(UITestIdentifiers.PeriodSwitcher.customTo).tap()
        _ = waitFor(UITestIdentifiers.PeriodSwitcher.customApply)
        capture("Custom Period, Calendar")
    }

    /// All time: a range title without arrows (Penpot "Transactions — All Time").
    func test_allTime() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("AllTime"))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.dateSwitcherPrevious))
        capture("All Time")
    }

    /// A week in the longest date format between the arrows (AC: shrinks to fit on one line). Run it on
    /// the smallest supported iPhone: `device:"iPhone SE (3rd generation)"`.
    func test_longWeekTitle() {
        launch(fixture: "demo")
        openSettings()
        tapElement(UITestIdentifiers.Settings.dateFormatRow)
        tapElement(UITestIdentifiers.Settings.dateFormatOption("systemFull"))
        dismissSheetIfNeeded()
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Week"))
        _ = waitFor(UITestIdentifiers.Transactions.dateSwitcherPrevious)
        capture("Long Week Title")
    }

    /// The period menu open (Penpot "Transactions — Period Menu").
    func test_periodMenu() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        _ = waitFor(UITestIdentifiers.PeriodSwitcher.option("AllTime"))
        capture("Period Menu")
    }

    /// Today's "Weekly shopping" split as one row: its three parts merged, with the total and the split
    /// icon (ADR 0067).
    func test_splitRow() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.splitTotal), timeout: 15)
        capture("Split Row")
    }

    /// Overview › Shopping › Clothing & shoes: the list filtered by category shows the split's part in
    /// that category on its own, with the split's description.
    func test_categoryDrillDownWithSplitPart() {
        launch(fixture: "demo")
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.categoryRow(name: Constants.parentCategory), timeout: 15)
        tapElement(UITestIdentifiers.Overview.categoryRow(name: Constants.parentCategory))
        tapElement(UITestIdentifiers.Overview.categoryRow(name: Constants.partCategory))
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: Constants.partAmount), timeout: 10)
        capture("Category Drill-down, Split Part")
    }
}

// MARK: - Constants

private enum Constants {
    static let fixture = "recurring"
    static let fixedAmountDraft = "25"
    static let siriDraft = "4.5"
    /// Electricity (Any amount) and the Siri draft still interpreting.
    static let anyAmountDraft = "0"
    /// The demo "Weekly shopping" split: 54.20 + 18.90 + 24.00.
    static let splitTotal = "97.1"
    static let parentCategory = "Shopping"
    static let partCategory = "Clothing & shoes"
    /// The split's part in Clothing & shoes.
    static let partAmount = "24"
}
