import CoreUI
import XCTest

/// Settings → header card → About, and its Open-source libraries screens.
final class AboutUITests: BaseUITest {
    func testAboutShowsVersionAndEveryRow() {
        openAbout()
        XCTAssertTrue(waitFor(UITestIdentifiers.About.version).label.hasPrefix("Version "))
        for row in [
            UITestIdentifiers.About.supportAppRow,
            UITestIdentifiers.About.contactRow,
            UITestIdentifiers.About.shareRow,
            UITestIdentifiers.About.usageStatisticsToggle,
            UITestIdentifiers.About.privacyPolicyRow,
            UITestIdentifiers.About.termsOfUseRow,
            UITestIdentifiers.About.icons8Row,
            UITestIdentifiers.About.openSourceLibrariesRow
        ] {
            revealElement(row, in: UITestIdentifiers.About.list)
            XCTAssertTrue(element(row).exists, "Missing \(row)")
        }
        XCTAssertTrue(element(UITestIdentifiers.About.icons8Row).label.contains("Icons by Icons8"))
    }

    func testOpenSourceLibrariesPushTheLicenseText() {
        openAbout()
        revealElement(UITestIdentifiers.About.openSourceLibrariesRow, in: UITestIdentifiers.About.list)
        tapElement(UITestIdentifiers.About.openSourceLibrariesRow)
        assertNavigationBarTitle("Open-source libraries")

        tapElement(UITestIdentifiers.About.libraryRow(id: "factory"))
        assertNavigationBarTitle("Factory")
        XCTAssertTrue(waitFor(UITestIdentifiers.About.licenseText).label.contains("Permission is hereby granted"))
    }

    /// About › Support Keep opens the same donation sheet as Settings (AC #4).
    func testSupportAppOpensDonation() {
        openAbout()
        tapElement(UITestIdentifiers.About.supportAppRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.root, timeout: 10).exists)

        tapElement(UITestIdentifiers.Donation.closeButton)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Donation.root))
        assertNavigationBarTitle("About")
    }

    /// The simulator has no Mail app, so the `mailto:` link is refused and the address is copied.
    func testContactUsWithoutMailCopiesTheAddress() {
        openAbout()
        tapElement(UITestIdentifiers.About.contactRow)
        XCTAssertTrue(app.staticTexts["Email address copied"].waitForExistence(timeout: 5))
    }
}

// MARK: - Private Methods

private extension AboutUITests {
    func openAbout() {
        openSettingsDestination(UITestIdentifiers.Settings.headerCard)
        assertNavigationBarTitle("About")
    }
}
