import CoreUI
import XCTest

final class AppLaunchUITests: BaseUITest {
    override var extraLaunchArguments: [String] {
        // App lock already on: the stand-in cancels the automatic Face ID prompt, so the lock screen
        // stays until Unlock is tapped.
        testMethodName == "testAppLockCoversTheAppUntilUnlocked" ? [AppLaunchArguments.appLock, "locked"] : []
    }

    func testAppLockCoversTheAppUntilUnlocked() {
        _ = waitFor(UITestIdentifiers.AppLock.screen, timeout: 10)
        let title = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Keep is locked'"))
        XCTAssertTrue(title.firstMatch.exists, "No lock screen title")
        let unlock = waitForButton(UITestIdentifiers.AppLock.unlockButton)
        XCTAssertTrue(unlock.label.contains("Face ID"))
        unlock.tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.AppLock.screen), "Lock screen still up")
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.home].isHittable)
    }

    func testAllTabsVisible() {
        for id in [
            UITestIdentifiers.TabBar.home,
            UITestIdentifiers.TabBar.transactions,
            UITestIdentifiers.TabBar.add,
            UITestIdentifiers.TabBar.budget,
            UITestIdentifiers.TabBar.overview,
        ] {
            XCTAssertTrue(app.tabBars.buttons[id].waitForExistence(timeout: 5))
        }
    }

    func testAddTabPresentsFormFromEveryTabWithoutChangingSelection() {
        for tab in Self.contentTabs {
            tapTab(tab)

            tapAddTab()
            XCTAssertTrue(waitFor(UITestIdentifiers.Transactions.fromAmount).exists)

            dismissSheetIfNeeded()
            XCTAssertTrue(app.tabBars.buttons[tab].isSelected)
            XCTAssertFalse(app.tabBars.buttons[UITestIdentifiers.TabBar.add].isSelected)
        }
    }

    func testGearOpensSettingsFromEveryTabAndKeepsSelection() {
        for tab in Self.contentTabs {
            tapTab(tab)

            openSettings()
            assertNavigationBarTitle("Settings")

            dismissSheetIfNeeded()
            XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Settings.list))
            XCTAssertTrue(app.tabBars.buttons[tab].isSelected)
        }
    }

    func testHomeIsTheFirstTabAtLaunch() {
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.home].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.home].isSelected)
        XCTAssertTrue(waitFor(UITestIdentifiers.Home.screen).exists)
    }

    func testRelaunch_opensOnTheTabUsedLast() {
        tapTab(UITestIdentifiers.TabBar.budget)
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.budget].isSelected)

        relaunchKeepingData()

        let budget = app.tabBars.buttons[UITestIdentifiers.TabBar.budget]
        XCTAssertTrue(budget.waitForExistence(timeout: 5))
        XCTAssertTrue(budget.isSelected, "The app opens on the tab used last")
        XCTAssertFalse(app.tabBars.buttons[UITestIdentifiers.TabBar.home].isSelected)
    }

    func testNoHamburgerMenu() {
        XCTAssertFalse(app.buttons["sideMenu.menuButton"].waitForExistence(timeout: 1))
    }

    // MARK: - Helpers

    /// Every tab except the "+" slot.
    private static let contentTabs = [
        UITestIdentifiers.TabBar.home,
        UITestIdentifiers.TabBar.transactions,
        UITestIdentifiers.TabBar.budget,
        UITestIdentifiers.TabBar.overview,
    ]
}
