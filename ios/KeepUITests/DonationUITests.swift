import CoreUI
import XCTest

/// The donation sheet (Support Keep), on the mock donation service of Debug builds, and the one-time
/// support card on Overview that opens it. The outcome comes from `-dev.mock.donationOutcome`; without it
/// every purchase goes through, and `off` hides every entry point as in Release 1.0. `testSupportCard…` tests seed
/// the card's facts with `--ui-support-card`.
final class DonationUITests: BaseUITest {
    override var extraLaunchArguments: [String] {
        let outcome = Self.outcomes[testMethodName].map { [Constants.outcomeArgument, $0] } ?? []
        let card = testMethodName.hasPrefix(Constants.supportCardTestPrefix) ? [AppLaunchArguments.supportCard] : []
        return outcome + card
    }

    /// AC #5: tapping a tier only selects it; the Tip button buys it and ends on the thank-you state;
    /// Done closes the sheet.
    func testSelectedTier_TipButtonBuysIt_ShowsThankYou_DoneCloses() {
        openDonation()
        let button = waitFor(UITestIdentifiers.Donation.customButton)

        tapElement(UITestIdentifiers.Donation.tier(Constants.helpfulTip))

        XCTAssertTrue(waitUntil { button.label == "Tip €9.99" }, "Button didn't follow the selection: \(button.label)")
        XCTAssertTrue(element(UITestIdentifiers.Donation.tier(Constants.helpfulTip)).isSelected)
        XCTAssertFalse(element(UITestIdentifiers.Donation.thankYou).exists, "Selecting a tier must not buy it")
        button.tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.thankYou, timeout: 10).exists)
        tapElement(UITestIdentifiers.Donation.done)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Donation.root))
        XCTAssertTrue(waitFor(UITestIdentifiers.Settings.list).exists)
    }

    /// The sheet starts on Small tip × 1; the stepper multiplies the selected tier, and the button buys it.
    func testStepper_MultipliesTheSelectedTier() {
        openDonation()
        let button = waitFor(UITestIdentifiers.Donation.customButton)
        XCTAssertEqual(button.label, "Tip €0.99")

        // The stepper's identifier replaces its buttons' own ("Increment"): − comes first, then +.
        app.steppers[UITestIdentifiers.Donation.stepper].buttons.element(boundBy: 1).tap()
        XCTAssertTrue(waitUntil { button.label == "Tip €1.98" }, "Total didn't follow the stepper: \(button.label)")

        tapElement(UITestIdentifiers.Donation.tier(Constants.helpfulTip))
        XCTAssertTrue(waitUntil { button.label == "Tip €19.98" }, "Total didn't follow the selection: \(button.label)")
        button.tap()
        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.thankYou, timeout: 10).exists)
    }

    /// A failed purchase stays in the sheet with the error above the tiers.
    func testFailedPurchase_ShowsTheErrorInTheSheet() {
        openDonation()

        tip(Constants.helpfulTip)

        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.message, timeout: 10).label.contains("didn’t go through"))
        XCTAssertTrue(element(UITestIdentifiers.Donation.tier(Constants.helpfulTip)).exists)
    }

    /// Pending (Ask to Buy) says it waits for approval.
    func testPendingPurchase_SaysItWaitsForApproval() {
        openDonation()

        tip(Constants.helpfulTip)

        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.message, timeout: 10).label.contains("Waiting for approval"))
    }

    /// No products: the sheet offers Try Again instead of the tiers.
    func testUnavailable_OffersTryAgain() {
        openDonation()

        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.unavailable, timeout: 10).exists)
        XCTAssertTrue(element(UITestIdentifiers.Donation.tryAgain).exists)
        XCTAssertFalse(element(UITestIdentifiers.Donation.tier(Constants.helpfulTip)).exists)
    }

    // MARK: - Support card (Overview)

    /// AC #7: the card's button opens the donation sheet; after a donation the card is gone.
    func testSupportCard_OpensTheSheet_ADonationHidesIt() {
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.SupportCard.root, timeout: 10).exists)

        tapElement(UITestIdentifiers.SupportCard.supportButton)
        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.root, timeout: 10).exists)
        tip(Constants.helpfulTip)
        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.thankYou, timeout: 10).exists)
        tapElement(UITestIdentifiers.Donation.done)

        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.Donation.root))
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.SupportCard.root))
    }

    /// AC #7: × hides the card, and it stays hidden when Overview shows again.
    func testSupportCard_Dismissed_StaysHidden() {
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.SupportCard.root, timeout: 10).exists)

        tapElement(UITestIdentifiers.SupportCard.dismissButton)
        XCTAssertTrue(waitForNonExistence(UITestIdentifiers.SupportCard.root))

        tapTab(UITestIdentifiers.TabBar.transactions)
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.dateSwitcherTitle).exists)
        XCTAssertFalse(element(UITestIdentifiers.SupportCard.root).exists)
    }

    // MARK: - Tips off (Release 1.0)

    /// With tips off in the build (`-dev.mock.donationOutcome off`), the card stays away even with its facts
    /// seeded, and Settings and About have no Support Keep row; their other rows stay.
    func testSupportCard_TipsOff_NoCardAndNoSupportKeepRows() {
        tapTab(UITestIdentifiers.TabBar.overview)
        XCTAssertTrue(waitFor(UITestIdentifiers.Overview.dateSwitcherTitle).exists)
        XCTAssertFalse(element(UITestIdentifiers.SupportCard.root).exists)

        openSettings()
        XCTAssertTrue(element(UITestIdentifiers.Settings.rateAppRow).exists)
        XCTAssertFalse(element(UITestIdentifiers.Settings.supportAppRow).exists)

        tapElement(UITestIdentifiers.Settings.headerCard)
        XCTAssertTrue(waitFor(UITestIdentifiers.About.contactRow).exists)
        XCTAssertFalse(element(UITestIdentifiers.About.supportAppRow).exists)
    }
}

// MARK: - Private Methods

private extension DonationUITests {
    static let outcomes: [String: String] = [
        "testFailedPurchase_ShowsTheErrorInTheSheet": "failed",
        "testPendingPurchase_SaysItWaitsForApproval": "pending",
        "testUnavailable_OffersTryAgain": "unavailable",
        "testSupportCard_TipsOff_NoCardAndNoSupportKeepRows": "off"
    ]

    /// Selects `tier` and taps the Tip button.
    func tip(_ tier: String) {
        tapElement(UITestIdentifiers.Donation.tier(tier))
        tapElement(UITestIdentifiers.Donation.customButton)
    }

    func openDonation() {
        openSettingsDestination(UITestIdentifiers.Settings.supportAppRow)
        XCTAssertTrue(waitFor(UITestIdentifiers.Donation.root, timeout: 10).exists)
    }
}

// MARK: - Constants

private enum Constants {
    static let outcomeArgument = "-dev.mock.donationOutcome"
    static let supportCardTestPrefix = "testSupportCard"
    /// The €9.99 tier.
    static let helpfulTip = "10"
}
