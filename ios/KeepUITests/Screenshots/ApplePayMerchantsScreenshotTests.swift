import CoreUI
import XCTest

/// Settings › Apple Pay › Merchants (Penpot page "Apple Pay", boards "Merchants / Light|Dark"
/// and "Merchants / Light|Dark — Empty"). Needs an iOS 27 simulator: the Apple Pay row is hidden below.
final class ApplePayMerchantsScreenshotTests: BaseScreenshotTest {
    func test_list() {
        launch(fixture: "apple-pay", extraArguments: [AppLaunchArguments.applePay, "connected"])
        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        tapElement(UITestIdentifiers.ApplePay.merchantsRow)
        // The mappings come from the fixture, loaded after launch-time hydration.
        _ = waitFor(UITestIdentifiers.ApplePay.merchantRow("Pet Zone Sm"), timeout: 15)
        capture("List")
    }

    func test_empty() {
        launch(fixture: "apple-pay-no-merchants", extraArguments: [AppLaunchArguments.applePay, "connected"])
        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        tapElement(UITestIdentifiers.ApplePay.merchantsRow)
        _ = waitFor(UITestIdentifiers.ApplePay.merchantsEmpty)
        capture("Empty")
    }
}
