import XCTest
@testable import AppUI

/// The tab the app opens on: the one used last, Home on the first launch.
final class AppTabLaunchTests: XCTestCase {
    func testFirstLaunch_opensOnHome() {
        XCTAssertEqual(AppTab.launchTab(storedRawValue: nil), .home)
    }

    func testEveryRealTab_isRestored() {
        for tab in [AppTab.home, .transactions, .budget, .overview] {
            XCTAssertEqual(AppTab.launchTab(storedRawValue: tab.storedRawValue), tab, "\(tab)")
        }
    }

    func testPlusSlot_isNeverStoredNorRestored() {
        XCTAssertNil(AppTab.add.storedRawValue)
        XCTAssertEqual(AppTab.launchTab(storedRawValue: AppTab.add.rawValue), .home)
    }

    func testUnknownValue_opensOnHome() {
        XCTAssertEqual(AppTab.launchTab(storedRawValue: "favorites"), .home, "a tab this build doesn't have")
        XCTAssertEqual(AppTab.launchTab(storedRawValue: ""), .home)
    }

    func testStoredValues_areStable() {
        // Stored on the device; renaming a case would reset users to Home once.
        XCTAssertEqual(AppTab.home.storedRawValue, "home")
        XCTAssertEqual(AppTab.transactions.storedRawValue, "transactions")
        XCTAssertEqual(AppTab.budget.storedRawValue, "budget")
        XCTAssertEqual(AppTab.overview.storedRawValue, "overview")
    }
}
