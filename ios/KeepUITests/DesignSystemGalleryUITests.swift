import CoreUI
import XCTest

/// Smoke test for the developer-only design system gallery: it opens from the launch argument and
/// renders in both appearances.
final class DesignSystemGalleryUITests: BaseUITest {
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        configureAppLog()
        app.launchArguments = Self.defaultLaunchArguments + [AppLaunchArguments.designSystemGallery]
        app.launch()
    }

    func testGalleryOpensAndSwitchesToDark() {
        XCTAssertTrue(waitFor(UITestIdentifiers.DesignSystemGallery.root).exists)

        let darkToggle = app.switches[UITestIdentifiers.DesignSystemGallery.darkToggle].firstMatch
        XCTAssertTrue(darkToggle.waitForExistence(timeout: 5))
        XCTAssertEqual(darkToggle.value as? String, "0")
        // A plain tap lands on the "Dark" label, which doesn't flip a SwiftUI toggle, so tap the switch.
        // A tap made while the full-screen cover is still animating in is dropped, so retry a few times.
        var turnedOn = false
        for _ in 0..<Constants.tapAttempts where !turnedOn {
            darkToggle.switches.firstMatch.tap()
            let isOn = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: darkToggle)
            turnedOn = XCTWaiter.wait(for: [isOn], timeout: Constants.toggleTimeout) == .completed
        }
        XCTAssertTrue(turnedOn, "The Dark toggle didn't turn on")
        XCTAssertTrue(app.descendants(matching: .any)[UITestIdentifiers.DesignSystemGallery.root].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["bg-surface"].firstMatch.exists)
    }

    private enum Constants {
        static let tapAttempts = 3
        static let toggleTimeout: TimeInterval = 2
    }
}
