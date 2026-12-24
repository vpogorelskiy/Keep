import Analytics
import FactoryKit
import HelpApi
import XCTest
@testable import Help

/// The features report tip events to the same controller that configured TipKit at launch.
@MainActor
final class HelpRegistrationsTests: XCTestCase {
    // MARK: - Public Methods

    override func tearDown() async throws {
        Container.shared.reset()
    }

    func testFeatureTipEvents_IsTheLaunchController() {
        Container.shared.analyticsService.register { MockAnalyticsService() }

        let reporter = Container.shared.featureTipEvents()
        let controller = Container.shared.featureTipsController()

        XCTAssertTrue(reporter === controller)
        XCTAssertTrue(Container.shared.featureTipsController() === controller, "One controller for the app's lifetime")
    }

    func testFeatureTipPreviewing_IsTheLaunchController_AndPreviewsAreShared() {
        Container.shared.analyticsService.register { MockAnalyticsService() }

        let previewing = Container.shared.featureTipPreviewing()
        let controller = Container.shared.featureTipsController()
        previewing.previewOnNextTrigger()

        XCTAssertTrue(previewing === controller)
        XCTAssertNotNil(
            Container.shared.featureTipPreviews().previewIDs[.splitReceipt],
            "The anchors read the previews the controller starts"
        )
    }

    func testFeatureTipAnchoring_ObservesThePreviewsTheControllerStarts() throws {
        let anchoring = try XCTUnwrap(Container.shared.featureTipAnchoring() as? TipKitFeatureTipAnchoring)

        XCTAssertTrue(anchoring.previews === Container.shared.featureTipPreviews())
        XCTAssertTrue(
            Container.shared.featureTipAnchoring() === Container.shared.featureTipAnchoring(),
            "One anchoring for the app's lifetime"
        )
    }
}
