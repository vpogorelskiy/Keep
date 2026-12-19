import CoreUI
import XCTest

/// Settings › Apple Pay › Merchants. Needs an iOS 27 simulator: the Apple Pay row is hidden
/// below. The fixture's mappings are loaded after launch-time hydration.
final class ApplePayMerchantsUITests: BaseUITest {
    // MARK: - Public Variables

    override var launchFixture: String? { Constants.fixture }

    override var extraLaunchArguments: [String] { [AppLaunchArguments.applePay, "connected"] }

    // MARK: - Tests

    func testMerchantsRow_opensTheListWithEachMerchantsCategory() {
        openMerchants()

        assertNavigationBarTitle("Merchants")
        XCTAssertTrue(waitForLabel(of: element(UITestIdentifiers.ApplePay.merchantRow("Lidl")), containing: "Groceries"))
        XCTAssertTrue(
            waitForLabel(of: element(UITestIdentifiers.ApplePay.merchantRow("Pet Zone Sm")), containing: "No category"),
            "a mapping whose category was deleted"
        )
    }

    func testTappingAMerchant_picksAnotherCategory() {
        openMerchants()

        tapElement(UITestIdentifiers.ApplePay.merchantRow("Lidl"))
        tapElement(UITestIdentifiers.Categories.row(name: "Restaurants & cafes"))

        let lidl = waitFor(UITestIdentifiers.ApplePay.merchantRow("Lidl"))
        XCTAssertTrue(waitForLabel(of: lidl, containing: "Restaurants & cafes"))
    }

    func testSwipingAMerchant_removesIt() {
        openMerchants()
        let benu = element(UITestIdentifiers.ApplePay.merchantRow("Benu Apoteka"))

        benu.swipeLeft()
        tapElement(UITestIdentifiers.ApplePay.merchantSwipeDelete)

        XCTAssertTrue(benu.waitForNonExistence(timeout: 5))
        XCTAssertTrue(element(UITestIdentifiers.ApplePay.merchantRow("Lidl")).exists)
    }

    // MARK: - Constants

    private enum Constants {
        static let fixture = "apple-pay"
    }
}

// MARK: - Private Methods

private extension ApplePayMerchantsUITests {
    func openMerchants() {
        openSettingsDestination(UITestIdentifiers.Settings.applePayRow)
        tapElement(UITestIdentifiers.ApplePay.merchantsRow)
        _ = waitFor(UITestIdentifiers.ApplePay.merchantRow("Lidl"), timeout: 15)
    }

    func waitForLabel(
        of element: XCUIElement,
        containing text: String
    ) -> Bool {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
        return XCTWaiter().wait(for: [expectation], timeout: 5) == .completed
    }
}
