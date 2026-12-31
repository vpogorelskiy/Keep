import CoreUI
import XCTest

/// Category list / form segment titles (English, `AppleLanguages=(en)` in setUp).
enum UITestCategoryTypeTitle {
    static let income = "Income"
    static let expense = "Expense"
}

/// Overview screen segment titles (English).
enum UITestOverviewTypeTitle {
    static let income = "Income"
    static let expenses = "Expenses"
}

/// Transaction form segment titles (English).
enum UITestTransactionTypeTitle {
    static let income = "Income"
    static let expense = "Expense"
    static let transfer = "Transfer"
}

/// Favorites "…" menu item titles (English). Menu items carry no accessibility identifiers.
enum UITestFavoritesMenuItem: String {
    case grid = "Grid"
    case list = "List"
    case edit = "Edit"
}

/// Accounts "…" Group-by menu item titles (English). Menu items carry no accessibility identifiers.
enum UITestAccountsMenuItem: String {
    case category = "Category"
    case type = "Type"
    case currency = "Currency"
}

/// Which type bucket to use on the Categories manage screen before adding a category.
enum UITestCategoryListType {
    case income
    case expense
}

/// Data fixtures the functional suites launch with (`DevTools/Resources/Fixtures/<name>.fixture.json`).
enum UITestFixture {
    /// Accounts, categories and one favorite (`UITestFixtureData`); no transactions.
    static let base = "ui-base"
    /// The same accounts and categories, with today's transactions.
    static let transactions = "ui-transactions"
    /// `ui-base` plus one recurring rule (`UITestFixtureData.recurringRule`), whose draft for today is
    /// in Transactions.
    static let recurring = "ui-recurring"
    static let demo = "demo"
    static let favorites = "favorites"
    static let overview = "overview"
    /// Home's full state: 10 favorites (Coffee … Salary, then Rent), the `budget` plan with
    /// this month's transactions, accounts in USD and EUR and a credit card with a negative balance.
    static let home = "home"
}

/// What the `ui-base` and `ui-transactions` fixtures contain.
enum UITestFixtureData {
    static let mainAccount = "Main Card"
    static let savingsAccount = "Savings"
    static let billsCategory = "Bills"
    static let foodCategory = "Food"
    static let salaryCategory = "Salary"
    static let favorite = "Daily Lunch"
    /// The newest row of `ui-transactions`, at the top of the list.
    static let newestAmount = "111"
    /// The monthly rule of `ui-recurring`, an expense from Main Card in Bills.
    static let recurringRule = "Gym"
    /// The amount of `recurringRule` and of its draft for today.
    static let recurringAmount = "30"
}

class BaseUITest: XCTestCase {
    var app: XCUIApplication!

    /// How long to wait for something that must happen. Generous because builds running beside the
    /// nightly can make one accessibility query or save take many seconds.
    static let loadedMachineTimeout: TimeInterval = 30

    /// The fixture this test's launch loads. A suite with mixed needs decides by `testMethodName`.
    var launchFixture: String? { nil }

    /// Launch arguments this test adds to `defaultLaunchArguments`.
    var extraLaunchArguments: [String] { [] }

    /// `false` launches with the usage statistics question unanswered, so the consent screen shows
    /// (`IntroGuideUITests`). Every other suite answers Not now and never sees it.
    var answersAnalyticsConsent: Bool { true }

    /// `defaultLaunchArguments`, without the consent answer when `answersAnalyticsConsent` is `false`.
    var baseLaunchArguments: [String] {
        var arguments = Self.defaultLaunchArguments
        if !answersAnalyticsConsent, let index = arguments.firstIndex(of: AppLaunchArguments.analyticsConsent) {
            arguments.removeSubrange(index...index + 1)
        }
        return arguments
    }

    /// `testFoo` from XCTest's `-[Suite testFoo]` test name.
    var testMethodName: String {
        let trimmed = name.trimmingCharacters(in: CharacterSet(charactersIn: "-[]"))
        return trimmed.split(separator: " ").last.map(String.init) ?? trimmed
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        configureAppLog()
        var arguments = baseLaunchArguments
        if let launchFixture {
            arguments += [AppLaunchArguments.uiFixture, launchFixture]
        }
        app.launchArguments = arguments + extraLaunchArguments
        app.launch()
        waitForLaunchFixture()
    }

    override func tearDownWithError() throws {
        attachAppLog()
        try super.tearDownWithError()
    }

    /// The file this test's app launches mirror their `Logger` output to:
    /// `<ET_APP_LOG_DIR>/<Suite>/<test>.log`. The UI-test lanes set `ET_APP_LOG_DIR` to
    /// `fastlane/test_output/<run>/app-logs`; outside the lanes it's a temporary folder.
    var appLogFile: URL {
        let environment = ProcessInfo.processInfo.environment
        let directory = environment[AppLogConstants.directoryKey].flatMap { $0.isEmpty ? nil : $0 }
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.temporaryDirectory.appendingPathComponent(AppLogConstants.fallbackFolder)
        let suite = String(describing: type(of: self))
        return directory
            .appendingPathComponent(suite, isDirectory: true)
            .appendingPathComponent("\(testMethodName).log")
    }

    /// Points the app's log mirror at `appLogFile`, starting from an empty file. Call before
    /// `app.launch()` in suites that create their own `XCUIApplication`.
    func configureAppLog() {
        try? FileManager.default.removeItem(at: appLogFile)
        app.launchEnvironment[AppLaunchArguments.appLogFileEnvironmentKey] = appLogFile.path
    }

    /// Clean store, the usage statistics question answered (Not now) and no analytics, English UI.
    /// Suites with their own `setUp` add to it; `answersAnalyticsConsent` drops the answer.
    static var defaultLaunchArguments: [String] {
        [
            AppLaunchArguments.uiTesting,
            AppLaunchArguments.resetStorage,
            AppLaunchArguments.analyticsConsent, "not-shared",
            AppLaunchArguments.disableAnalytics,
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US",
        ]
    }

    /// Terminates and launches the app again, keeping the store and preferences. For tests of
    /// behavior across a relaunch; launch state belongs in `launchFixture` and `extraLaunchArguments`.
    func relaunchKeepingData() {
        app.terminate()
        app.launchArguments.removeAll { $0 == AppLaunchArguments.resetStorage }
        app.launch()
    }

    func element(_ id: String, type: XCUIElement.ElementType = .any) -> XCUIElement {
        app.descendants(matching: type)[id]
    }

    func waitFor(_ id: String, timeout: TimeInterval = BaseUITest.loadedMachineTimeout) -> XCUIElement {
        // Always resolve to `.firstMatch`: compound accessibility rows expose several
        // elements with the same identifier, and resolving `.element` from a multi-match
        // query (or a query whose match count changes between lookups) makes later calls
        // (tap/coordinate/snapshot) fail with "multiple matching elements".
        let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: timeout))
        return element
    }

    /// Waits for a `Button` matching the identifier. Prefer over `waitFor` when the
    /// intent is to assert on a button's enabled state — the `.any` query in `waitFor`
    /// can surface a disabled wrapper (e.g. a SwiftUI toolbar `Other`) whose
    /// `isEnabled` is `true`, hiding the actual button's disabled state.
    func waitForButton(_ id: String, timeout: TimeInterval = BaseUITest.loadedMachineTimeout) -> XCUIElement {
        let button = app.buttons.matching(identifier: id).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: timeout), "Button \(id) not found")
        return button
    }

    func waitForNonExistence(_ id: String, timeout: TimeInterval = 5) -> Bool {
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
            .waitForNonExistence(timeout: timeout)
    }

    /// Polls a control's accessibility value until it settles to a canonical "0"/"1"/
    /// "true"/"false" string, so a value read right after an interaction isn't stale.
    @discardableResult
    func readsControlValue(_ element: XCUIElement, timeout: TimeInterval = 3) -> String? {
        let deadline = Date().addingTimeInterval(timeout)
        var value = element.value as? String
        while Date() < deadline {
            value = element.value as? String
            let normalized = value?.lowercased()
            if normalized == "1" || normalized == "0" || normalized == "true" || normalized == "false" {
                break
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return value
    }

    /// Polls `condition` until it holds or `timeout` passes, for UI state that updates asynchronously
    /// (selection traits, enabled state).
    func waitUntil(timeout: TimeInterval = 3, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return condition()
    }

    /// Taps the navigation bar's back button once (pops a pushed picker without closing the sheet).
    func popNavigation() {
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 3), "No back button")
        back.tap()
    }

    /// Taps a button of an alert with a text field once the alert has stopped moving.
    ///
    /// The software keyboard can minimize while XCUITest types, which re-centers the alert, and come back
    /// before a tap aimed at the lower position lands.
    func tapAlertButton(_ button: XCUIElement) {
        // No keyboard is fine (a hardware one is in use): the frame check below still applies.
        _ = app.keyboards.firstMatch.waitForExistence(timeout: 2)
        var frame = CGRect.null
        var stableSince = Date()
        let isSettled = waitUntil(timeout: 5) {
            let current = button.frame
            if current != frame {
                frame = current
                stableSince = Date()
            }
            return Date().timeIntervalSince(stableSince) >= 0.5
        }
        XCTAssertTrue(isSettled, "The alert's button never stopped moving")
        button.tap()
    }

    func tapElement(_ id: String) {
        let element = waitFor(id)
        // Tap by coordinate (first match's center) rather than calling `tap()`, which can
        // fail with "multiple matching elements" on compound accessibility rows (a row
        // whose icon, name and chevron are separate elements carrying the row's identifier).
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    func tapTab(_ id: String) {
        let tabButton = app.tabBars.buttons[id]
        XCTAssertTrue(tabButton.waitForExistence(timeout: 5))
        // Sheets (e.g. Settings, with Categories pushed inside it) cover the tab bar.
        // Dismiss them first so the tab becomes reachable again.
        if !tabButton.isHittable {
            dismissSheetIfNeeded()
        }
        tabButton.tap()
    }

    /// Taps the invisible overlay covering the middle "add transaction" tab bar slot
    /// (see `AddTabHitArea`), not the system tab bar button — the overlay is what
    /// actually receives the touch.
    func tapAddTab() {
        tapElement(UITestIdentifiers.TabBar.add)
    }

    /// Opens the Settings sheet with the gear button on the current tab, closing any
    /// sheet that covers the tab first.
    func openSettings() {
        if !settingsButton.waitForExistence(timeout: 1) || !settingsButton.isHittable {
            dismissSheetIfNeeded()
        }
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 5))
        settingsButton.tap()
        // A tap that lands while another sheet is still animating away doesn't present
        // Settings (SwiftUI drops the presentation); tap once more in that case.
        if !element(UITestIdentifiers.Settings.list).waitForExistence(timeout: 2), settingsButton.isHittable {
            settingsButton.tap()
        }
        _ = waitFor(UITestIdentifiers.Settings.list)
    }

    /// Opens Settings and taps the row with `rowIdentifier` (e.g. `Settings.categoriesRow`),
    /// which pushes its screen inside the Settings sheet.
    func openSettingsDestination(_ rowIdentifier: String) {
        openSettings()
        revealElement(rowIdentifier, in: UITestIdentifiers.Settings.list)
        tapElement(rowIdentifier)
    }

    /// Home › All favorites: the Favorites screen with its "…" menu, edit mode and list layout. Needs at
    /// least one favorite (Home offers the link only then).
    func openAllFavorites() {
        tapTab(UITestIdentifiers.TabBar.home)
        tapElement(UITestIdentifiers.Home.allFavoritesButton)
        _ = waitFor(UITestIdentifiers.Favorites.moreButton)
    }

    /// Opens Settings › Manage › Accounts (also reachable from Home's Balance card; see `HomeUITests`).
    /// Does nothing when the Accounts list is already on screen (e.g. a second `addAccount`).
    func openAccounts() {
        if element(UITestIdentifiers.Accounts.list).exists { return }
        openSettingsDestination(UITestIdentifiers.Settings.accountsRow)
    }

    /// Scrolls the list with `listIdentifier` until the element with `identifier` is in
    /// the hierarchy and hittable. Lazy lists don't create rows below the fold.
    func revealElement(_ identifier: String, in listIdentifier: String) {
        let target = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        let list = app.descendants(matching: .any).matching(identifier: listIdentifier).firstMatch
        for _ in 0..<Self.maxRevealSwipes {
            if target.exists && target.isHittable { return }
            list.swipeUp(velocity: .slow)
        }
    }

    /// Closes whatever covers the current tab: pops screens pushed inside a sheet, then
    /// closes the sheet, until the tab root's gear button is reachable again.
    func dismissSheetIfNeeded() {
        for _ in 0..<Self.maxDismissSteps {
            if settingsButton.exists && settingsButton.isHittable { return }
            let leadingButton = app.navigationBars.buttons
                .matching(NSPredicate(format: "identifier != %@", UITestIdentifiers.Navigation.settingsButton))
                .allElementsBoundByIndex
                .first { $0.isHittable }
            guard let leadingButton else { return }
            leadingButton.tap()
            _ = settingsButton.waitForExistence(timeout: 1)
        }
    }

    /// The gear button on the visible tab root.
    private var settingsButton: XCUIElement {
        app.navigationBars.buttons[UITestIdentifiers.Navigation.settingsButton].firstMatch
    }

    /// Enough to pop a few pushed screens and close the sheet underneath them.
    private static let maxDismissSteps = 5

    /// Enough to reach the bottom of the Settings list.
    private static let maxRevealSwipes = 6

    /// Fixture data arrives after launch-time hydration, so the first wait for it gets longer.
    fileprivate static let fixtureTimeout: TimeInterval = 15

    func tapEditButton(_ identifier: String) {
        tapElement(identifier)
    }

    func tapDoneButton(_ identifier: String) {
        tapElement(identifier)
    }

    func assertNavigationBarTitle(_ title: String, timeout: TimeInterval = 5) {
        XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: timeout))
    }

    func addAccount(named name: String) {
        openAccounts()
        if element(UITestIdentifiers.Accounts.row(name: name)).waitForExistence(timeout: 1) {
            return
        }
        tapElement(UITestIdentifiers.Accounts.addAccountRow)
        let nameField = waitFor(UITestIdentifiers.Accounts.nameField)
        nameField.tap()
        nameField.typeText(name)
        tapElement(UITestIdentifiers.Accounts.saveButton)
        _ = waitFor(UITestIdentifiers.Accounts.row(name: name))
    }

    /// Opens the icon picker from a form's icon preview and waits for the sheet.
    func openIconPicker(from iconRow: String) {
        tapElement(iconRow)
        _ = waitFor(UITestIdentifiers.IconPicker.confirmButton)
    }

    /// Searches in the open icon picker and waits for the results.
    func searchIcons(_ query: String) {
        let field = waitFor(UITestIdentifiers.IconPicker.searchField)
        field.tap()
        field.typeText(query)
        _ = waitFor(UITestIdentifiers.IconPicker.resultsHeader)
    }

    /// Searches in the open icon picker, then selects `iconId` from the results.
    func searchAndSelectIcon(_ query: String, iconId: String) {
        searchIcons(query)
        waitForButton(UITestIdentifiers.IconPicker.tile(iconId)).tap()
    }

    /// Checks that the icon picker's chips are laid out in this order; `sections` are chip suffixes.
    func assertIconPickerChipOrder(_ sections: [String], file: StaticString = #filePath, line: UInt = #line) {
        let positions = sections.map { waitFor(UITestIdentifiers.IconPicker.chipPrefix + $0).frame.minX }
        XCTAssertEqual(positions, positions.sorted(), "Chips aren't in the order \(sections)", file: file, line: line)
    }

    func isIconSelected(_ iconId: String) -> Bool {
        waitForButton(UITestIdentifiers.IconPicker.tile(iconId)).isSelected
    }

    func addCategory(
        named name: String,
        parentName: String? = nil,
        listType: UITestCategoryListType = .expense
    ) {
        if !element(UITestIdentifiers.Categories.list).waitForExistence(timeout: 1) {
            openSettingsDestination(UITestIdentifiers.Settings.categoriesRow)
        }
        if element(UITestIdentifiers.Categories.row(name: name)).waitForExistence(timeout: 1) {
            return
        }
        selectCategoriesScreenType(listType)
        if element(UITestIdentifiers.Categories.emptyStateCTA).waitForExistence(timeout: 1) {
            tapElement(UITestIdentifiers.Categories.emptyStateCTA)
        } else {
            waitFor(UITestIdentifiers.Categories.addButton).tap()
        }
        XCTAssertTrue(waitFor(UITestIdentifiers.Categories.typeRow).exists)
        let nameField = waitFor(UITestIdentifiers.Categories.nameField)
        nameField.tap()
        nameField.typeText(name)
        if let parentName {
            tapElement(UITestIdentifiers.Categories.parentRow)
            tapElement(UITestIdentifiers.Categories.row(name: parentName))
        }
        tapElement(UITestIdentifiers.Categories.saveButton)
        _ = waitFor(UITestIdentifiers.Categories.row(name: name))
    }

    func selectCategoriesScreenType(_ listType: UITestCategoryListType) {
        let title = listType == .income ? UITestCategoryTypeTitle.income : UITestCategoryTypeTitle.expense
        tapSegment(withIdentifier: UITestIdentifiers.Categories.typePicker, title: title)
    }

    /// Taps a segment of the Add Transaction type control (a capsule control of buttons).
    func selectTransactionType(_ title: String) {
        tapSegment(withIdentifier: UITestIdentifiers.Transactions.typeSegment, title: title)
    }

    /// Opens the Favorites "…" menu, picks `item` and waits for `resultIdentifier` (the list, the Done
    /// button, …), so a choice that didn't take effect fails here rather than later.
    func chooseFavoritesMenuItem(
        _ item: UITestFavoritesMenuItem,
        until resultIdentifier: String
    ) {
        tapElement(UITestIdentifiers.Favorites.moreButton)
        let menuItem = app.buttons[item.rawValue].firstMatch
        XCTAssertTrue(menuItem.waitForExistence(timeout: 3), "No \"\(item.rawValue)\" in the Favorites menu")
        menuItem.tap()
        let result = app.descendants(matching: .any).matching(identifier: resultIdentifier).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 3), "\"\(item.rawValue)\" didn't show \(resultIdentifier)")
    }

    /// Opens the accounts list's "…" Group-by menu, picks a grouping (menu items are found by their
    /// English titles) and waits for the section header the choice produces, so a choice that
    /// didn't re-group the list fails here rather than later.
    func chooseAccountsGrouping(_ item: UITestAccountsMenuItem, untilHeader header: String) {
        tapElement(UITestIdentifiers.Accounts.menuButton)
        let menuItem = app.buttons[item.rawValue].firstMatch
        XCTAssertTrue(menuItem.waitForExistence(timeout: 3), "No \"\(item.rawValue)\" in the Group-by menu")
        menuItem.tap()
        XCTAssertTrue(
            app.staticTexts[header].waitForExistence(timeout: 3),
            "\"\(item.rawValue)\" didn't regroup the list into a \"\(header)\" section"
        )
    }

    func selectOverviewType(income: Bool) {
        let title = income ? UITestOverviewTypeTitle.income : UITestOverviewTypeTitle.expenses
        tapSegment(withIdentifier: UITestIdentifiers.Overview.typePicker, title: title)
    }

    func selectCategoryInForm(categoryName: String, categoryRowIdentifier: String) {
        tapElement(categoryRowIdentifier)
        tapElement(UITestIdentifiers.Categories.row(name: categoryName))
    }

    private func tapSegment(withIdentifier identifier: String, title: String) {
        // The container identifier (e.g. `categories.typePicker`) is not always exposed in
        // the accessibility tree — SwiftUI may surface the segmented control under a parent
        // container's identifier instead. So treat the container query as best-effort and
        // fall back to the app-wide segmented control when it isn't found.
        let picker = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        if picker.waitForExistence(timeout: 2) {
            let segmentButton = picker.buttons[title]
            if segmentButton.waitForExistence(timeout: 2) {
                segmentButton.tap()
                return
            }
        }
        let fallback = app.segmentedControls.buttons[title]
        XCTAssertTrue(fallback.waitForExistence(timeout: 2), "Segment '\(title)' not found for \(identifier)")
        fallback.tap()
    }

    /// Opens a form's account picker and taps the account's row. While the picker is open, checks
    /// its one deviation from the management list: only the accounts list shows — no net
    /// worth card and no Group-by menu — while the Add Account row stays.
    func selectAccountInForm(accountName: String, accountRowIdentifier: String) {
        tapElement(accountRowIdentifier)
        XCTAssertFalse(element(UITestIdentifiers.Accounts.netWorthCard).exists, "The account picker shows the net worth card")
        XCTAssertFalse(element(UITestIdentifiers.Accounts.menuButton).exists, "The account picker shows the Group-by menu")
        XCTAssertTrue(waitFor(UITestIdentifiers.Accounts.addAccountRow).exists, "The account picker lost its Add Account row")
        tapElement(UITestIdentifiers.Accounts.row(name: accountName))
    }

    func openAddTransactionForm() {
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.fromAmount)
    }

    /// Types an amount on the visible keypad (Add Transaction or a split sheet), one key per
    /// character; "." is the decimal separator key.
    func enterAmountOnKeypad(_ amount: String) {
        for character in amount {
            let identifier = character == "."
                ? UITestIdentifiers.Keypad.decimalSeparator
                : UITestIdentifiers.Keypad.key(String(character))
            tapElement(identifier)
        }
    }
}

// MARK: - Launch fixture

private extension BaseUITest {
    /// Fixtures load after launch-time hydration, so a form opened right away can have no accounts.
    /// Waits for the last entity type `FixtureLoader` writes for a `ui-*` fixture (categories,
    /// accounts, transactions, favorites, then recurring rules and their drafts). Tests with another
    /// fixture wait for their own rows.
    func waitForLaunchFixture() {
        let lastWrittenRow: String
        switch launchFixture {
        case UITestFixture.base:
            tapTab(UITestIdentifiers.TabBar.home)
            lastWrittenRow = UITestIdentifiers.Home.favorite(name: UITestFixtureData.favorite)
        case UITestFixture.transactions:
            tapTab(UITestIdentifiers.TabBar.transactions)
            lastWrittenRow = UITestIdentifiers.Transactions.row(amount: UITestFixtureData.newestAmount)
        case UITestFixture.recurring:
            // The rule's draft: the generator runs after the fixture's rules are stored.
            tapTab(UITestIdentifiers.TabBar.transactions)
            lastWrittenRow = UITestIdentifiers.Transactions.row(amount: UITestFixtureData.recurringAmount)
        default:
            return
        }
        _ = waitFor(lastWrittenRow, timeout: Self.fixtureTimeout)
    }
}

// MARK: - App log

private extension BaseUITest {
    /// Attaches the app's log to the result (kept only when the test fails) and prints its path.
    func attachAppLog() {
        let file = appLogFile
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let attachment = XCTAttachment(contentsOfFile: file)
        attachment.name = "App log — \(testMethodName)"
        attachment.lifetime = .deleteOnSuccess
        add(attachment)
        if testRun?.hasSucceeded == false {
            print("App log of failed test \(testMethodName): \(file.path)")
        }
    }
}

private enum AppLogConstants {
    /// Set by the Fastfile through `TEST_RUNNER_ET_APP_LOG_DIR`.
    static let directoryKey = "ET_APP_LOG_DIR"
    static let fallbackFolder = "ET-app-logs"
}
