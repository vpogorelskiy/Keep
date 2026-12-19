import CoreUI
import XCTest

/// The donation sheet (Penpot page "Support Keep", boards "Donation / …"), opened from Settings.
/// States come from the mock donation service's `-dev.mock.donationOutcome`.
final class DonationScreenshotTests: BaseScreenshotTest {
    func test_default() {
        open()
        _ = waitFor(UITestIdentifiers.Donation.tier(Constants.helpfulTip))
        capture("Default")
    }

    func test_loading() {
        open(outcome: "loading")
        capture("Loading")
    }

    func test_purchasing() {
        open(outcome: "purchasing")
        tip(Constants.helpfulTip)
        capture("Purchasing")
    }

    func test_pending() {
        open(outcome: "pending")
        tip(Constants.helpfulTip)
        _ = waitFor(UITestIdentifiers.Donation.message, timeout: 10)
        capture("Pending")
    }

    func test_failed() {
        open(outcome: "failed")
        tip(Constants.helpfulTip)
        _ = waitFor(UITestIdentifiers.Donation.message, timeout: 10)
        capture("Failed")
    }

    func test_unavailable() {
        open(outcome: "unavailable")
        _ = waitFor(UITestIdentifiers.Donation.unavailable, timeout: 10)
        capture("Unavailable")
    }

    func test_thankYou() {
        open()
        tip(Constants.helpfulTip)
        _ = waitFor(UITestIdentifiers.Donation.thankYou, timeout: 10)
        capture("Thank You")
    }
}

// MARK: - Private Methods

private extension DonationScreenshotTests {
    /// Selects `tier` and taps the Tip button.
    func tip(_ tier: String) {
        tapElement(UITestIdentifiers.Donation.tier(tier))
        tapElement(UITestIdentifiers.Donation.customButton)
    }

    func open(outcome: String? = nil) {
        launch(extraArguments: outcome.map { [Constants.outcomeArgument, $0] } ?? [])
        openSettingsDestination(UITestIdentifiers.Settings.supportAppRow)
        _ = waitFor(UITestIdentifiers.Donation.root, timeout: 10)
    }
}

// MARK: - Constants

private enum Constants {
    static let outcomeArgument = "-dev.mock.donationOutcome"
    /// The €9.99 tier.
    static let helpfulTip = "10"
}
