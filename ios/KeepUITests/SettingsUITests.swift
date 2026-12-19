import CoreUI
import XCTest

final class SettingsUITests: BaseUITest {
    override var launchFixture: String? {
        testMethodName == "testUSDateFormatAppliesToTransactionsDayPeriod" ? UITestFixture.transactions : nil
    }

    override var extraLaunchArguments: [String] {
        guard let appLockMode = Self.appLockModes[testMethodName] else { return [] }
        return [AppLaunchArguments.appLock, appLockMode]
    }

    func testOpenSettingsFromGearButton() {
        openSettings()
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.list).exists)
        assertNavigationBarTitle("Settings")
    }

    func testManageRowsPushInsideSettings() {
        for (row, title) in [
            (UITestIdentifiers.Settings.categoriesRow, "Categories"),
            (UITestIdentifiers.Settings.currenciesRow, "Currencies"),
            (UITestIdentifiers.Settings.tagsRow, "Tags"),
            (UITestIdentifiers.Settings.headerCard, "About")
        ] {
            openSettingsDestination(row)
            assertNavigationBarTitle(title)
            app.navigationBars[title].buttons.firstMatch.tap()
            XCTAssertTrue(waitFor(UITestIdentifiers.Settings.list).exists)
            dismissSheetIfNeeded()
        }
    }

    /// Developer screen (Debug/Beta builds): loading the demo fixture, then adding random
    /// transactions into its accounts, each confirmed by an alert.
    func testDevAddTransactionsLoadsFixtureAndCreatesTransactions() {
        openSettingsDestination(UITestIdentifiers.DevAddTransactions.row)
        assertNavigationBarTitle("Add Transactions")

        let fixtureField = waitFor(UITestIdentifiers.DevAddTransactions.fixtureNameField)
        XCTAssertFalse((fixtureField.value as? String ?? "").isEmpty)
        // The form is lazy and the button sits below the fold.
        let form = app.collectionViews.firstMatch
        form.swipeUp(velocity: .slow)
        tapElement(UITestIdentifiers.DevAddTransactions.loadFixtureButton)
        let fixtureAlert = app.alerts.matching(NSPredicate(format: "label BEGINSWITH 'Fixture'")).firstMatch
        XCTAssertTrue(fixtureAlert.waitForExistence(timeout: 15), "No fixture alert")
        XCTAssertTrue(fixtureAlert.label.hasSuffix("loaded"), "Unexpected alert: \(fixtureAlert.label)")
        fixtureAlert.buttons.firstMatch.tap()
        form.swipeDown(velocity: .slow)

        // The count is remembered between runs, so read it instead of assuming the default.
        app.steppers.firstMatch.buttons["Increment"].tap()
        let count = waitFor(UITestIdentifiers.DevAddTransactions.countField).value as? String ?? ""
        tapElement(UITestIdentifiers.DevAddTransactions.createButton)
        let createdAlert = app.alerts["\(count) Transactions added"]
        XCTAssertTrue(createdAlert.waitForExistence(timeout: 10), "No '\(count) Transactions added' alert")
        createdAlert.buttons.firstMatch.tap()
    }

    func testSectionsFollowMockupOrder() {
        openSettings()
        assertVerticalOrder([
            UITestIdentifiers.Settings.headerCard,
            UITestIdentifiers.Settings.categoriesRow,
            UITestIdentifiers.Settings.currenciesRow,
            UITestIdentifiers.Settings.tagsRow,
            UITestIdentifiers.Settings.themeRow,
            UITestIdentifiers.Settings.defaultCurrencyRow,
            UITestIdentifiers.Settings.dateFormatRow,
            UITestIdentifiers.Settings.appLanguageRow,
            UITestIdentifiers.Settings.voiceLanguageRow
        ])
        attachScreenshot(named: "settings-top")
        revealElement(UITestIdentifiers.Settings.eraseDataRow, in: UITestIdentifiers.Settings.list)
        assertVerticalOrder([
            UITestIdentifiers.Settings.sharingRow,
            UITestIdentifiers.Settings.exportCSVRow,
            UITestIdentifiers.Settings.importCSVRow,
            UITestIdentifiers.Settings.addDefaultDataRow,
            UITestIdentifiers.Settings.appLockToggle,
            UITestIdentifiers.Settings.supportAppRow,
            UITestIdentifiers.Settings.rateAppRow,
            UITestIdentifiers.Settings.eraseDataRow,
        ])
        attachScreenshot(named: "settings-scrolled")
        list(swipeUpUntilBottom: UITestIdentifiers.Settings.list)
        attachScreenshot(named: "settings-developer")
    }

    /// Shared access and Import open their screens for everyone (nothing is locked any more).
    func testDataSharingRowsOpenTheirScreens() {
        openSettingsDestination(UITestIdentifiers.Settings.sharingRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.SharedAccess.screen).exists)
        dismissSheetIfNeeded()

        openSettingsDestination(UITestIdentifiers.Settings.importCSVRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Import.startScreen).exists)
    }

    /// The header card shows the app and opens About (AC #2).
    func testHeaderCardOpensAbout() {
        openSettings()
        let card = waitFor(UITestIdentifiers.Settings.headerCard)
        XCTAssertTrue(card.label.contains("Keep"), "Header card label: \(card.label)")
        XCTAssertTrue(card.label.contains("Version "))
        card.tap()
        assertNavigationBarTitle("About")
    }

    /// Support Keep opens the donation sheet over Settings; closing it returns to Settings (AC #3).
    func testSupportAppOpensDonation() {
        openSettingsDestination(UITestIdentifiers.Settings.supportAppRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.tier(Constants.helpfulTip), timeout: 10).exists)

        tapElement(UITestIdentifiers.Donation.closeButton)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Donation.root))
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.list).exists)
    }

    /// Rate app opens the App Store outside the app, which a UI test can't follow: only the row is
    /// checked here; its write-review address has a unit test (AC #3).
    func testRateAppRowIsThere() {
        openSettings()
        revealElement(UITestIdentifiers.Settings.rateAppRow, in: UITestIdentifiers.Settings.list)
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.rateAppRow).label.contains("Rate app"))
    }

    func testSharedAccessRowShowsItsValue() {
        openSettings()
        revealElement(UITestIdentifiers.Settings.sharingRow, in: UITestIdentifiers.Settings.list)
        let sharingRow = waitFor(UITestIdentifiers.Settings.sharingRow)
        XCTAssertTrue(sharingRow.label.contains("Shared access"))
        XCTAssertTrue(sharingRow.label.contains("Disabled"))
    }

    // MARK: - App lock (stand-in authenticator: the simulator has no passcode)

    func testAppLockTurnsOnAndPicksADelay() {
        openSettings()
        revealElement(UITestIdentifiers.Settings.appLockToggle, in: UITestIdentifiers.Settings.list)
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.appLockFootnote).label.contains("Face ID"))
        XCTAssertFalse(element(UITestIdentifiers.Settings.appLockDelayRow).exists, "Require shows only when on")

        let toggle = app.switches[UITestIdentifiers.Settings.appLockToggle].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(readsControlValue(toggle), "0")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { self.readsControlValue(toggle) == "1" }, "App lock didn't turn on")

        let delayRow = waitFor(UITestIdentifiers.Settings.appLockDelayRow)
        XCTAssertTrue(delayRow.label.contains("Immediately"))
        delayRow.tap()
        assertNavigationBarTitle("Require")
        tapElement(UITestIdentifiers.Settings.appLockDelayOption("one_minute"))
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.appLockDelayRow).label.contains("After 1 minute"))
    }

    func testAppLockIsDisabledWithoutPasscode() {
        openSettings()
        revealElement(UITestIdentifiers.Settings.appLockToggle, in: UITestIdentifiers.Settings.list)
        let toggle = app.switches[UITestIdentifiers.Settings.appLockToggle].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertFalse(toggle.isEnabled)
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.appLockFootnote).label.contains("set a passcode"))
    }

    func testThemeRowNavigatesToThemePicker() {
        openSettings()
        tapElement(UITestIdentifiers.Settings.themeRow)
        XCTAssertTrue(app.navigationBars["Appearance"].waitForExistence(timeout: 5))
    }

    func testDefaultCurrencyRowNavigatesToCurrencyList() {
        openSettings()
        tapElement(UITestIdentifiers.Settings.defaultCurrencyRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Currencies.list).exists)
        assertNavigationBarTitle("Default Currency")
    }

    func testDateFormatRowOpensPickerSheet() {
        openSettings()
        tapElement(UITestIdentifiers.Settings.dateFormatRow)
        for format in Self.dateFormatIds {
            XCTAssertTrue(waitFor(UITestIdentifiers.Settings.dateFormatOption(format)).exists)
        }
    }

    /// Picks the US numeric format and checks it in Settings and in the Transactions day switcher.
    /// Screenshots of each step are attached to the result bundle.
    func testUSDateFormatAppliesToTransactionsDayPeriod() {
        let testStart = Date()
        openSettings()
        _ = waitFor(UITestIdentifiers.Settings.dateFormatRow)
        attachScreenshot(named: "01-settings")

        tapElement(UITestIdentifiers.Settings.dateFormatRow)
        let usOption = UITestIdentifiers.Settings.dateFormatOption("monthDayNumeric")
        _ = waitFor(usOption)
        attachScreenshot(named: "02-date-format-picker")

        tapElement(usOption)
        XCTAssertTrue(waitForNonExistence(usOption))
        XCTAssertTrue(
            element(UITestIdentifiers.Settings.dateFormatRow, showingUSDateSince: testStart)
                .waitForExistence(timeout: 5)
        )

        tapTab(UITestIdentifiers.TabBar.transactions)
        XCTAssertTrue(
            element(UITestIdentifiers.Transactions.dateSwitcher, showingUSDateSince: testStart)
                .waitForExistence(timeout: 5)
        )
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: UITestFixtureData.newestAmount))
        attachScreenshot(named: "03-transactions-us-day")
    }

    // MARK: - First day of week

    func testFirstWeekdayPickerSavesTheChosenDay() {
        openSettings()
        tapElement(UITestIdentifiers.Settings.firstWeekdayRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.firstWeekdayOption(0)).exists, "System default")
        let monday = UITestIdentifiers.Settings.firstWeekdayOption(2)
        tapElement(monday)

        XCTAssertTrue(waitForNonExistence(monday))
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND label CONTAINS 'Monday'", UITestIdentifiers.Settings.firstWeekdayRow))
            .firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    // MARK: - Helpers

    /// Swipes the list a few more times so the Debug-only developer card is on screen.
    private func list(swipeUpUntilBottom identifier: String) {
        let list = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        for _ in 0..<2 { list.swipeUp(velocity: .slow) }
    }

    /// Fails unless the elements appear top to bottom in the given order.
    private func assertVerticalOrder(_ identifiers: [String], file: StaticString = #filePath, line: UInt = #line) {
        let minYs = identifiers.map { waitFor($0).frame.minY }
        for (index, pair) in zip(minYs, minYs.dropFirst()).enumerated() where pair.0 >= pair.1 {
            XCTFail("\(identifiers[index]) is not above \(identifiers[index + 1])", file: file, line: line)
        }
    }

    /// `--ui-app-lock` mode per test; the others launch without it (App lock unavailable).
    private static let appLockModes: [String: String] = [
        "testAppLockTurnsOnAndPicksADelay": "available",
        "testAppLockIsDisabledWithoutPasscode": "unavailable",
        "testSectionsFollowMockupOrder": "available"
    ]

    private static let dateFormatIds = [
        "systemFull", "system", "monthDayText", "dayMonthNumeric", "monthDayNumeric", "iso",
    ]

    private static let usDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MM/dd/yyyy"
        return formatter
    }()

    /// The element with `identifier` whose label shows today's date in US format. Accepts the date at
    /// `start` too, so a run that crosses midnight still passes.
    private func element(_ identifier: String, showingUSDateSince start: Date) -> XCUIElement {
        let startDate = Self.usDateFormatter.string(from: start)
        let today = Self.usDateFormatter.string(from: Date())
        return app.descendants(matching: .any)
            .matching(NSPredicate(
                format: "identifier == %@ AND (label CONTAINS %@ OR label CONTAINS %@)",
                identifier, startDate, today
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

// MARK: - Constants

private enum Constants {
    /// The €9.99 tier of the mock donation service.
    static let helpfulTip = "10"
}
