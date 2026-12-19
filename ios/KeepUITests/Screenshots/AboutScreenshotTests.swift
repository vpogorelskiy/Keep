import CoreUI
import XCTest

/// Settings → header card → About (Penpot page "About") and its Open-source libraries screens.
final class AboutScreenshotTests: BaseScreenshotTest {
    func test_default() {
        launch()
        openSettingsDestination(UITestIdentifiers.Settings.headerCard)
        _ = waitFor(UITestIdentifiers.About.version)
        capture("Default")
    }

    /// A build with tips off (Release 1.0): Support starts with Contact us.
    func test_tipsOff() {
        launch(extraArguments: ["-dev.mock.donationOutcome", "off"])
        openSettingsDestination(UITestIdentifiers.Settings.headerCard)
        _ = waitFor(UITestIdentifiers.About.version)
        capture("Tips Off")
    }

    func test_openSourceLibraries() {
        launch()
        openSettingsDestination(UITestIdentifiers.Settings.headerCard)
        revealElement(UITestIdentifiers.About.openSourceLibrariesRow, in: UITestIdentifiers.About.list)
        tapElement(UITestIdentifiers.About.openSourceLibrariesRow)
        _ = waitFor(UITestIdentifiers.About.libraryRow(id: "factory"))
        capture("Open-Source Libraries")

        tapElement(UITestIdentifiers.About.libraryRow(id: "factory"))
        _ = waitFor(UITestIdentifiers.About.licenseText)
        capture("License")
    }
}
