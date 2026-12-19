import Assets
import XCTest

/// Keeps `AppConstants.name` in step with the strings the system reads without running our code, and
/// checks how the token in catalog strings is filled in. Why the three static strings exist:
/// `AppConstants`.
final class AppNameTests: XCTestCase {
    func testBundleDisplayNameIsTheAppConstant() {
        let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String

        XCTAssertEqual(displayName, AppConstants.name)
    }

    func testFaceIDUsageDescriptionNamesTheApp() {
        let description = Bundle.main.localizedString(forKey: "NSFaceIDUsageDescription", value: nil, table: "InfoPlist")

        XCTAssertTrue(description.contains(AppConstants.name), description)
    }

    func testAppIntentDescriptionNamesTheApp() {
        let description = Bundle.main.localizedString(forKey: "walletPayment.intent.description", value: nil, table: nil)

        XCTAssertTrue(description.contains(AppConstants.name), description)
    }

    func testResolvingAppNameReplacesEveryToken() {
        let text = "\(AppConstants.nameToken) is open. Unlock \(AppConstants.nameToken)."

        XCTAssertEqual(text.resolvingAppName(), "\(AppConstants.name) is open. Unlock \(AppConstants.name).")
    }

    func testResolvingAppNameLeavesFormatSpecifiersAlone() {
        let text = "“%@” was saved by a newer version of \(AppConstants.nameToken). 100%"

        XCTAssertEqual(text.resolvingAppName(), "“%@” was saved by a newer version of \(AppConstants.name). 100%")
    }
}
