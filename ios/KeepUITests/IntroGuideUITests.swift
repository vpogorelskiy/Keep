import CoreUI
import XCTest

/// The first-launch intro (IntroGuide) with its usage statistics question (ADR 0050) and About › Support › Share usage
/// statistics. These tests launch with the question unanswered; `--uitesting` keeps Firebase out, so an
/// answer only changes the stored choice.
final class IntroGuideUITests: BaseUITest {
    override var answersAnalyticsConsent: Bool { false }

    func testFirstLaunchAsksWithTwoEqualButtonsAndNoSwitch() {
        _ = waitFor(UITestIdentifiers.AnalyticsConsent.screen, timeout: 10)
        let share = waitForButton(UITestIdentifiers.AnalyticsConsent.share)
        let notNow = waitForButton(UITestIdentifiers.AnalyticsConsent.notNow)
        XCTAssertEqual(share.label, "Share")
        XCTAssertEqual(notNow.label, "Not now")
        XCTAssertEqual(share.frame.size, notNow.frame.size, "Share and Not now must have the same weight")
        XCTAssertEqual(app.switches.count, 0, "Nothing on the consent screen is preselected")
    }

    func testShareClosesTheScreenTurnsTheSettingOnAndIsRemembered() {
        waitForButton(UITestIdentifiers.AnalyticsConsent.share, timeout: 10).tap()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.AnalyticsConsent.screen))
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.home].waitForExistence(timeout: 5))
        XCTAssertEqual(usageStatisticsToggleValue(), "1")

        relaunchKeepingData()
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.home].waitForExistence(timeout: 10))
        XCTAssertFalse(element(UITestIdentifiers.AnalyticsConsent.screen).exists, "Asked again after Share")
    }

    func testNotNowClosesTheScreenLeavesTheSettingOffAndIsRemembered() {
        waitForButton(UITestIdentifiers.AnalyticsConsent.notNow, timeout: 10).tap()

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.AnalyticsConsent.screen))
        XCTAssertEqual(usageStatisticsToggleValue(), "0")

        relaunchKeepingData()
        XCTAssertTrue(app.tabBars.buttons[UITestIdentifiers.TabBar.home].waitForExistence(timeout: 10))
        XCTAssertFalse(element(UITestIdentifiers.AnalyticsConsent.screen).exists, "Asked again after Not now")
    }

    func testAboutToggleChangesTheAnswerBothWaysAndKeepsIt() {
        waitForButton(UITestIdentifiers.AnalyticsConsent.notNow, timeout: 10).tap()
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.AnalyticsConsent.screen))

        let toggle = usageStatisticsToggle()
        XCTAssertEqual(readsControlValue(toggle), "0")
        toggle.switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { self.readsControlValue(toggle) == "1" }, "Sharing didn't turn on")

        relaunchKeepingData()
        XCTAssertFalse(element(UITestIdentifiers.AnalyticsConsent.screen).exists)
        let relaunchedToggle = usageStatisticsToggle()
        XCTAssertEqual(readsControlValue(relaunchedToggle), "1", "Turning sharing on didn't stick")
        relaunchedToggle.switches.firstMatch.tap()
        XCTAssertTrue(waitUntil { self.readsControlValue(relaunchedToggle) == "0" }, "Sharing didn't turn off")

        relaunchKeepingData()
        XCTAssertEqual(readsControlValue(usageStatisticsToggle()), "0", "Turning sharing off didn't stick")
    }
}

// MARK: - Private Methods

private extension IntroGuideUITests {
    /// Opens About (the Settings header card) and scrolls to Support › Share usage statistics.
    func usageStatisticsToggle() -> XCUIElement {
        openSettingsDestination(UITestIdentifiers.Settings.headerCard)
        revealElement(UITestIdentifiers.About.usageStatisticsToggle, in: UITestIdentifiers.About.list)
        let toggle = app.switches[UITestIdentifiers.About.usageStatisticsToggle].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        return toggle
    }

    func usageStatisticsToggleValue() -> String? {
        readsControlValue(usageStatisticsToggle())
    }
}
