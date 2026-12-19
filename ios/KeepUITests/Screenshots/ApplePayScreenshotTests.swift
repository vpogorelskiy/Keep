import CoreUI
import XCTest

/// Settings › Apple Pay (Penpot page "Apple Pay", boards "Apple Pay / Light|Dark" and
/// "Apple Pay / Light|Dark — Connected"). Needs an iOS 27 simulator: the row is hidden below.
final class ApplePayScreenshotTests: BaseScreenshotTest {
    func test_default() {
        launch(fixture: "apple-pay")
        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        _ = waitFor(UITestIdentifiers.ApplePay.stepButton("addShortcut"))
        capture("Default")
    }

    func test_connected() {
        launch(fixture: "apple-pay", extraArguments: [AppLaunchArguments.applePay, "connected"])
        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        // The account name comes from the fixture, loaded after launch-time hydration.
        _ = waitFor(UITestIdentifiers.ApplePay.cardPicker("DebitMastercard"), timeout: 15)
        capture("Connected")
    }
}
