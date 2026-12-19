import CoreUI
import XCTest

/// The first-launch usage statistics question (Penpot page "Analytics Consent"). Its switch in About ›
/// Support is in `AboutScreenshotTests` ("Default").
final class AnalyticsConsentScreenshotTests: BaseScreenshotTest {
    override var answersAnalyticsConsent: Bool { false }

    func test_default() {
        launch()
        _ = waitFor(UITestIdentifiers.AnalyticsConsent.screen, timeout: 15)
        capture("Default")
    }
}
