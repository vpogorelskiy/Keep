import CoreUI
import XCTest

/// The feature tips (ADR 0062), forced on with `--ui-show-tips`: their popovers and where
/// they point.
final class FeatureTipsScreenshotTests: BaseScreenshotTest {
    func test_holdToSpeak() {
        // On the launch tab (Home): the popover covers the tab bar, so no tab can be tapped while it shows.
        launch(fixture: "home", extraArguments: [AppLaunchArguments.showTips, Constants.holdToSpeakID])
        XCTAssertTrue(app.staticTexts[Constants.holdToSpeakTitle].waitForExistence(timeout: 15))
        capture("Hold to Speak")
    }

    func test_splitReceipt() {
        launch(fixture: "demo", extraArguments: [AppLaunchArguments.showTips, Constants.splitReceiptID])
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.splitButton, timeout: 15)
        XCTAssertTrue(splitReceiptTip.waitForExistence(timeout: 5))
        capture("Split a Receipt")
    }

    /// Settings › Developer › Preview Tips shows the tip although its rules don't match yet.
    func test_splitReceiptPreview() {
        // No tip is forced on, so they follow their rules: the fixture's transactions were loaded
        // straight into the store, never saved through the form, so no `transaction-saved` event was
        // donated and the split tip's rule (4 saves) can't match.
        launch(fixture: "demo", extraArguments: [AppLaunchArguments.showTips, AppLaunchArguments.showTipsNone])
        tapTab(UITestIdentifiers.TabBar.transactions)
        tapAddTab()
        _ = waitFor(UITestIdentifiers.Transactions.splitButton, timeout: 15)
        // Nothing to wait for in an assertion that something did not happen: the 2 seconds bound how
        // long the popover may take to appear.
        XCTAssertFalse(splitReceiptTip.waitForExistence(timeout: 2))
        dismissSheetIfNeeded()

        openSettings()
        revealElement(UITestIdentifiers.Settings.previewTipsRow, in: UITestIdentifiers.Settings.list)
        tapElement(UITestIdentifiers.Settings.previewTipsRow)
        dismissSheetIfNeeded()
        tapAddTab()
        XCTAssertTrue(splitReceiptTip.waitForExistence(timeout: 5))
        capture("Split a Receipt Preview")
    }

    // MARK: - Helpers

    private var splitReceiptTip: XCUIElement {
        app.staticTexts[Constants.splitReceiptTitle]
    }
}

// MARK: - Constants

private enum Constants {
    /// `FeatureTipID` raw values (HelpApi, which the UI tests don't import).
    static let holdToSpeakID = "hold-to-speak"
    static let splitReceiptID = "split-receipt"
    /// The tips' English titles; the screenshot plan runs in `en`.
    static let holdToSpeakTitle = "Hold + to speak"
    static let splitReceiptTitle = "Split a receipt"
}
