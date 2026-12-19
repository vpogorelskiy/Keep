import CoreUI
import XCTest

/// The screens shown on the App Store product page, with the boards on the Penpot page
/// "App Store Screenshots". `fastlane store_screenshots` runs them once per store language with that
/// language's data (`StoreScreenshotValues`); `screen_screenshots screen:AppStore` runs them in English.
final class AppStoreScreenshotTests: BaseScreenshotTest {
    // MARK: - Public Variables

    /// This run's language and data.
    let values = StoreScreenshotValues.current

    // MARK: - Public Methods

    /// A failure in one of 20 languages is easier to read with the screen it happened on.
    override func record(_ issue: XCTIssue) {
        var issue = issue
        issue.add(XCTAttachment(screenshot: XCUIScreen.main.screenshot()))
        super.record(issue)
    }

    func test_addExpense() {
        openTransactions()
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 15)
        enterAmountOnKeypad(values.amount)
        tapElement(UITestIdentifiers.Transactions.categoryRow)
        pickCategory(values.category)
        tapElement(UITestIdentifiers.Transactions.noteRow)
        // Return commits the note and closes the overlay.
        waitFor(UITestIdentifiers.Transactions.notesField).typeText(values.note + "\n")
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Transactions.notesField))
        capture("Add Expense")
    }

    func test_transactions() {
        openTransactions()
        // A month fills the list; the default day shows only a few rows.
        tapElement(UITestIdentifiers.Transactions.dateSwitcher)
        tapElement(UITestIdentifiers.PeriodSwitcher.option("Month"))
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: values.earlierRowAmount))
        capture("Transactions")
    }

    func test_voice() {
        launchStore(fixture: values.fixture, extraArguments: [
            AppLaunchArguments.voiceTranscript, values.transcript,
            AppLaunchArguments.voicePreset, "listening"
        ])
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: values.firstRowAmount), timeout: 15)
        waitFor(UITestIdentifiers.TabBar.addHitArea, timeout: 15).press(forDuration: Constants.holdDuration)
        _ = waitFor(UITestIdentifiers.VoiceInput.doneButton)
        // The sheet is on screen before its presentation animation has finished.
        sleep(1)
        capture("Voice")
    }

    func test_split() {
        openTransactions()
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount, timeout: 15)
        enterAmountOnKeypad(values.receiptTotal)
        tapElement(UITestIdentifiers.Transactions.categoryRow)
        pickCategory(values.category)
        tapElement(UITestIdentifiers.Transactions.splitButton)
        _ = waitFor(UITestIdentifiers.Split.sheetAmount)
        enterAmountOnKeypad(values.groceriesPart)
        tapElement(UITestIdentifiers.Split.sheetConfirmButton)

        tapElement(UITestIdentifiers.Split.addCategoryRow)
        _ = waitFor(UITestIdentifiers.Split.sheetAmount)
        enterAmountOnKeypad(values.pharmacyPart)
        tapElement(UITestIdentifiers.Transactions.categoryRow)
        pickCategory(values.pharmacy)
        tapElement(UITestIdentifiers.Split.sheetConfirmButton)

        tapElement(UITestIdentifiers.Split.assignRemainingRow)
        pickCategory(values.clothing)
        _ = waitFor(UITestIdentifiers.Split.row(name: values.clothing))
        capture("Split")
    }

    func test_drafts() {
        launchStore(fixture: values.draftsFixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: values.draftAmount), timeout: 15)
        capture("Drafts")
    }

    func test_budget() {
        launchStore(fixture: values.fixture)
        tapTab(UITestIdentifiers.TabBar.budget)
        _ = waitFor(UITestIdentifiers.Budget.linesList, timeout: 15)
        capture("Budget")
    }

    func test_overview() {
        launchStore(fixture: values.fixture)
        tapTab(UITestIdentifiers.TabBar.overview)
        _ = waitFor(UITestIdentifiers.Overview.donutChart, timeout: 15)
        _ = waitFor(UITestIdentifiers.Overview.list)
        capture("Overview")
    }
}

// MARK: - Private Methods

private extension AppStoreScreenshotTests {
    func openTransactions() {
        launchStore(fixture: values.fixture)
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: values.firstRowAmount), timeout: 15)
    }

    /// Picks a category in the open picker through its search field: where a row sits depends on the
    /// language's sort order, so scrolling to it can't be counted on.
    func pickCategory(_ name: String) {
        let search = app.searchFields.matching(identifier: UITestIdentifiers.Categories.searchField).firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5), "No category search field")
        search.tap()
        search.typeText(name)
        tapElement(UITestIdentifiers.Categories.row(name: name))
    }

    /// `launch(fixture:extraArguments:)` in the run's language and region (the base arguments pin English).
    func launchStore(fixture: String, extraArguments: [String] = []) {
        var arguments = baseLaunchArguments
        for key in [Constants.languagesKey, Constants.localeKey] {
            if let index = arguments.firstIndex(of: key) {
                arguments.removeSubrange(index...index + 1)
            }
        }
        arguments += [
            Constants.languagesKey, "(\(values.appLanguage))",
            Constants.localeKey, values.appleLocale,
            AppLaunchArguments.uiFixture, fixture,
            // Tips are off in Release 1.0: no support card, no Support Keep row.
            Constants.donationOutcomeKey, Constants.tipsOff
        ]
        app.launchArguments = arguments + extraArguments
        app.launch()
    }
}

// MARK: - Constants

private enum Constants {
    static let holdDuration: TimeInterval = 0.8
    static let languagesKey = "-AppleLanguages"
    static let localeKey = "-AppleLocale"
    static let donationOutcomeKey = "-dev.mock.donationOutcome"
    static let tipsOff = "off"
}
