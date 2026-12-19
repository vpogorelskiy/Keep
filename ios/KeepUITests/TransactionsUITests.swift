import CoreUI
import XCTest

final class TransactionsUITests: BaseUITest {
    override var launchFixture: String? {
        switch testMethodName {
        case "testAddTransactionViaAddTab": UITestFixture.base
        case "testRecurringDraftSwipesToSkip": UITestFixture.recurring
        default: UITestFixture.transactions
        }
    }

    func testAddTransactionViaAddTab() {
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()

        _ = waitFor(UITestIdentifiers.Transactions.fromAmount)
        let saveButton = waitForButton(UITestIdentifiers.Transactions.saveButton)
        XCTAssertFalse(saveButton.isEnabled, "Without drafts, a zero amount can't be saved")
        enterAmountOnKeypad("42")
        XCTAssertTrue(saveButton.isEnabled)

        tapElement(UITestIdentifiers.Transactions.saveButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "42")).exists)
    }

    func testTransactionRowTapOpensEditTransaction() {
        tapElement(UITestIdentifiers.Transactions.row(amount: "55"))
        // The redesigned sheet has no "Edit Transaction" title; its amount area is enough. It shows
        // the amount as text inside the area (keypad entry).
        let amountArea = waitFor(UITestIdentifiers.Transactions.fromAmount)
        let amountText = amountArea.descendants(matching: .staticText)
            .matching(NSPredicate(format: "label CONTAINS %@", "55")).firstMatch
        XCTAssertTrue(amountArea.label.contains("55") || amountText.waitForExistence(timeout: 3))
    }

    func testSwipeTrailingDeleteTransaction() {
        let row = waitFor(UITestIdentifiers.Transactions.row(amount: "77"))
        row.swipeLeft()
        let deleteButton = app.buttons["Delete"].firstMatch
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 3))
        deleteButton.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.row(amount: "77")))
    }

    /// A recurring rule's draft is listed with the drafts, and its trailing swipe skips the
    /// occurrence instead of deleting it.
    func testRecurringDraftSwipesToSkip() {
        let row = waitFor(UITestIdentifiers.Transactions.row(amount: UITestFixtureData.recurringAmount))
        XCTAssertTrue(row.label.contains(UITestFixtureData.recurringRule), "Unexpected row: \(row.label)")
        row.swipeLeft()
        let skip = app.buttons.matching(identifier: UITestIdentifiers.Transactions.swipeSkip).firstMatch
        XCTAssertTrue(skip.waitForExistence(timeout: 3), "No Skip on a recurring draft")
        XCTAssertEqual(skip.label, "Skip")
        skip.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.row(amount: UITestFixtureData.recurringAmount)))
    }

    // MARK: - Search

    func testSearchOpensAboveKeyboardAndHidesTabBar() {
        openSearch()

        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 3), "the field is focused right away")
        let field = element(UITestIdentifiers.Transactions.searchField)
        XCTAssertLessThanOrEqual(field.frame.maxY, keyboard.frame.minY, "the field sits above the keyboard")
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.searchButton))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.TabBar.addHitArea), "the + hit area hides with the bar")
        XCTAssertTrue(element(UITestIdentifiers.Transactions.dateSwitcher).exists, "the period switcher stays")
        attachScreenshot(named: "search-open")

        // With the keyboard down nothing covers the bottom edge, so the tab bar must be hidden itself.
        field.typeText("\n")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 3))
        XCTAssertTrue(wait(for: transactionsTab, toBeHittable: false), "the tab bar is hidden")
        XCTAssertTrue(field.exists, "search stays open after the search key")
    }

    func testSearchFiltersLiveAndShowsResultCount() {
        openSearch()
        waitFor(UITestIdentifiers.Transactions.searchField).typeText("111")

        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "111")).exists)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.row(amount: "222")))
        XCTAssertTrue(summaryCard(containing: "1 result").waitForExistence(timeout: 3))
        attachScreenshot(named: "search-results")
    }

    func testSearchClearKeepsSearchOpen() {
        openSearch()
        waitFor(UITestIdentifiers.Transactions.searchField).typeText("111")
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.row(amount: "222")))

        tapElement(UITestIdentifiers.Transactions.searchClearButton)

        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "222")).exists)
        XCTAssertTrue(element(UITestIdentifiers.Transactions.searchField).exists)
        XCTAssertTrue(summaryCard(containing: "Total").exists)
    }

    func testSearchCloseRestoresListAndTabBar() {
        openSearch()
        waitFor(UITestIdentifiers.Transactions.searchField).typeText("111")
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.row(amount: "222")))

        tapElement(UITestIdentifiers.Transactions.searchCloseButton)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.searchField))
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "222")).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.searchButton).exists)
        XCTAssertTrue(wait(for: transactionsTab, toBeHittable: true), "the tab bar comes back")
        XCTAssertTrue(waitFor(UITestIdentifiers.TabBar.addHitArea).exists, "and the + hit area with it")
    }

    func testSearchKeepsQueryWhenPeriodChanges() {
        openSearch()
        waitFor(UITestIdentifiers.Transactions.searchField).typeText("111\n")
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "111")).exists)

        tapElement(UITestIdentifiers.Transactions.dateSwitcherPrevious)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.row(amount: "111")))
        XCTAssertTrue(summaryCard(containing: "0 results").exists)

        tapElement(UITestIdentifiers.Transactions.dateSwitcherNext)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "111")).exists)
        XCTAssertEqual(element(UITestIdentifiers.Transactions.searchField).value as? String, "111")
    }

    // MARK: - Periods

    func testPeriodMenuOffersEveryPeriod() {
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        for period in ["Day", "Week", "Month", "Year", "Custom", "AllTime"] {
            XCTAssertTrue(waitFor(UITestIdentifiers.PeriodSwitcher.option(period)).exists, "\(period) in the menu")
        }
    }

    func testAllTimeRemovesTheArrows() {
        _ = waitFor(UITestIdentifiers.Transactions.dateSwitcherPrevious)
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("AllTime"))

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.dateSwitcherPrevious))
        XCTAssertFalse(element(UITestIdentifiers.Transactions.dateSwitcherNext).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.row(amount: "55")).exists, "every transaction is listed")
    }

    func testCustomPopoverCancelKeepsThePeriodAndOKAppliesIt() {
        let title = waitFor(UITestIdentifiers.Transactions.dateSwitcher)
        let dayTitle = title.label

        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Custom"))
        XCTAssertTrue(waitFor(UITestIdentifiers.PeriodSwitcher.customFrom).exists)
        XCTAssertTrue(waitFor(UITestIdentifiers.PeriodSwitcher.customTo).exists)
        tapElement(UITestIdentifiers.PeriodSwitcher.customCancel)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.PeriodSwitcher.customPopover))
        XCTAssertEqual(title.label, dayTitle)
        XCTAssertTrue(element(UITestIdentifiers.Transactions.dateSwitcherPrevious).exists, "still Day, with arrows")

        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Custom"))
        tapElement(UITestIdentifiers.PeriodSwitcher.customApply)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.PeriodSwitcher.customPopover))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.dateSwitcherPrevious), "Custom has no arrows")
        XCTAssertEqual(title.label, dayTitle, "the pickers opened on the displayed day")
    }

    func testCustomPopoverAppliesAChangedEndDate() throws {
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Month"))
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Custom"))

        // The pickers open on the month; move the end to its 15th.
        var components = Calendar.current.dateComponents([.year, .month], from: Date())
        components.day = 15
        let fifteenthDate = try XCTUnwrap(Calendar.current.date(from: components))
        waitFor(UITestIdentifiers.PeriodSwitcher.customTo).tap()
        let fifteenth = Self.monthDayFormatter.string(from: fifteenthDate)
        let dayButton = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", fifteenth)).firstMatch
        XCTAssertTrue(dayButton.waitForExistence(timeout: 5), "no \(fifteenth) in the calendar")
        dayButton.tap()
        // A tap outside the popover closes only the open calendar.
        tapOutsideThePopover()
        XCTAssertTrue(dayButton.waitForNonExistence(timeout: 5), "the calendar closed")
        XCTAssertTrue(element(UITestIdentifiers.PeriodSwitcher.customPopover).exists, "the popover stays")
        tapElement(UITestIdentifiers.PeriodSwitcher.customApply)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.PeriodSwitcher.customPopover))
        let title = element(UITestIdentifiers.Transactions.dateSwitcher)
        let titleEnd = Self.monthDayYearFormatter.string(from: fifteenthDate)
        expectation(for: NSPredicate(format: "label ENDSWITH %@", titleEnd), evaluatedWith: title)
        waitForExpectations(timeout: 5)
    }

    func testTappingOutsideTheCustomPopoverKeepsThePeriod() {
        let title = waitFor(UITestIdentifiers.Transactions.dateSwitcher)
        let dayTitle = title.label

        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Custom"))
        _ = waitFor(UITestIdentifiers.PeriodSwitcher.customPopover)
        tapOutsideThePopover()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.PeriodSwitcher.customPopover))
        XCTAssertEqual(title.label, dayTitle)
        XCTAssertTrue(element(UITestIdentifiers.Transactions.dateSwitcherPrevious).exists, "still Day, with arrows")
    }

    func testWeekTitleReadsAsARangeForVoiceOver() {
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Week"))

        let title = element(UITestIdentifiers.Transactions.dateSwitcher)
        expectation(for: NSPredicate(format: "label BEGINSWITH 'from '"), evaluatedWith: title)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(title.label.contains(" to "), title.label)
    }

    // MARK: - Collapsing title

    func testScrolledSummaryCollapsesIntoTitleAndTapScrollsToTop() {
        let list = waitFor(UITestIdentifiers.Transactions.list)
        list.swipeUp(velocity: .slow)

        // Collapsed: the title reads the period and its total instead of "Transactions".
        let collapsedTitle = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ AND label != %@",
            UITestIdentifiers.Transactions.navigationTitle, "Transactions"
        )).firstMatch
        XCTAssertTrue(collapsedTitle.waitForExistence(timeout: 3), "the summary collapses into the title")
        attachScreenshot(named: "scrolled")

        collapsedTitle.tap()

        let plainTitle = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ AND label == %@",
            UITestIdentifiers.Transactions.navigationTitle, "Transactions"
        )).firstMatch
        XCTAssertTrue(plainTitle.waitForExistence(timeout: 3), "back to the plain title at the top")
        XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.summaryCard).isHittable)
    }

    // MARK: - Helpers

    /// A day in the calendar of a date picker, e.g. "November 15" (its button label contains it).
    private static let monthDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMMM d"
        return formatter
    }()

    /// A day in the app's default (System) date format in US English, e.g. "Nov 15, 2026".
    private static let monthDayYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    private var transactionsTab: XCUIElement {
        app.tabBars.buttons[UITestIdentifiers.TabBar.transactions]
    }

    /// Waits for `element` to become (not) hittable; a hidden tab bar may also leave the hierarchy.
    private func wait(for element: XCUIElement, toBeHittable hittable: Bool, timeout: TimeInterval = 5) -> Bool {
        let predicate = hittable
            ? NSPredicate(format: "exists == true AND hittable == true")
            : NSPredicate(format: "exists == false OR hittable == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func openSearch() {
        tapTab(UITestIdentifiers.TabBar.transactions)
        let searchButton = app.buttons[UITestIdentifiers.Transactions.searchButton].firstMatch
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        let field = element(UITestIdentifiers.Transactions.searchField)
        // The first tap can land while the add sheet is still closing; tap again if needed.
        for _ in 0..<2 where !field.exists {
            searchButton.tap()
            _ = field.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(field.exists)
    }

    /// The summary card whose combined label contains `text` ("1 result", "Total").
    private func summaryCard(containing text: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(
                format: "identifier == %@ AND label CONTAINS %@",
                UITestIdentifiers.Transactions.summaryCard, text
            ))
            .firstMatch
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

// MARK: - Private Methods

private extension TransactionsUITests {
    /// A real touch over the list below the popover. There's no element to aim at: XCUITest
    /// "taps" an element under a popover through its accessibility dismiss action, not with a touch.
    func tapOutsideThePopover() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)).tap()
    }
}
