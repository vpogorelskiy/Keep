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
        capture("Split a Receipt")
    }
}

// MARK: - Constants

private enum Constants {
    /// `FeatureTipID` raw values (HelpApi, which the UI tests don't import).
    static let holdToSpeakID = "hold-to-speak"
    static let splitReceiptID = "split-receipt"
    /// The tip's English title; the screenshot plan runs in `en`.
    static let holdToSpeakTitle = "Hold + to speak"
}
