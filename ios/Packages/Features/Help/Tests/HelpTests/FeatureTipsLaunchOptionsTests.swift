import CoreUI
import HelpApi
import XCTest
@testable import Help

/// What a UI-test launch asks of the tips (ADR 0062).
@MainActor
final class FeatureTipsLaunchOptionsTests: XCTestCase {
    func testTesting_WithoutTheArgument_HidesEveryTip() {
        XCTAssertEqual(options(showTipsValue: nil).testing, .hideAll)
    }

    func testTesting_All_ShowsEveryTip() {
        XCTAssertEqual(options(showTipsValue: AppLaunchArguments.showTipsAll).testing, .showAll)
    }

    func testTesting_None_ForcesNoTipOn() {
        XCTAssertEqual(options(showTipsValue: AppLaunchArguments.showTipsNone).testing, .show([]))
    }

    func testTesting_Ids_ShowsThoseTips() {
        XCTAssertEqual(options(showTipsValue: "split-receipt").testing, .show([.splitReceipt]))
        XCTAssertEqual(
            options(showTipsValue: "hold-to-speak,split-receipt").testing,
            .show([.holdToSpeak, .splitReceipt])
        )
    }

    func testTesting_OutsideAUITestLaunch_AsksNothing() {
        let launchOptions = FeatureTipsLaunchOptions(
            isUITesting: false,
            resetsStorage: true,
            showTipsValue: AppLaunchArguments.showTipsAll
        )

        XCTAssertNil(launchOptions.testing)
        XCTAssertFalse(launchOptions.resetsDatastore)
    }
}

// MARK: - Helpers

private func options(showTipsValue: String?) -> FeatureTipsLaunchOptions {
    FeatureTipsLaunchOptions(
        isUITesting: true,
        resetsStorage: false,
        showTipsValue: showTipsValue
    )
}
