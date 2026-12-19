import AppIntentsTesting
import CoreUI
import XCTest

/// The app's real Siri and Apple Pay intents, run through `AppIntentsTesting` with the app open and with
/// it killed, when iOS starts it in the background for the intent. Each saves a draft, which
/// needs the storage registrations in place whatever started the process. What a draft contains is covered
/// by the `VoiceInput` and `WalletPayments` unit tests. Needs iOS 27; skipped below.
final class AppIntentsUITests: BaseUITest {
    // MARK: - Public Variables

    override var launchFixture: String? { Constants.fixture }

    override var extraLaunchArguments: [String] { [AppLaunchArguments.applePay, "connected"] }

    // MARK: - Constructors

    override func setUpWithError() throws {
        guard #available(iOS 27.0, *) else {
            throw XCTSkip("AppIntentsTesting needs iOS 27")
        }
        try super.setUpWithError()
        // The fixture is loaded after launch-time hydration.
        assertDraftIsListed(amount: Constants.fixtureDraftAmount)
    }

    // MARK: - Public Methods

    @MainActor
    func testSiriIntent_appOpen_savesDraft() async throws {
        try await runSiriIntent()

        assertDraftIsListed(amount: Constants.siriAmount)
    }

    @MainActor
    func testSiriIntent_appKilled_savesDraft() async throws {
        killApp()

        try await runSiriIntent()

        relaunchKeepingData()
        assertDraftIsListed(amount: Constants.siriAmount)
    }

    @MainActor
    func testApplePayIntent_appOpen_savesDraft() async throws {
        try await runApplePayIntent()

        assertDraftIsListed(amount: Constants.applePayAmount)
    }

    @MainActor
    func testApplePayIntent_appKilled_savesDraft() async throws {
        killApp()

        try await runApplePayIntent()

        relaunchKeepingData()
        assertDraftIsListed(amount: Constants.applePayAmount)
    }

    // MARK: - Constants

    private enum Constants {
        static let fixture = "apple-pay"
        /// The fixture's own draft, as its row's identifier shows the amount.
        static let fixtureDraftAmount = "5.8"
        static let siriAmount = "12.34"
        static let applePayAmount = "23.45"
        /// UI tests always run a Debug build.
        static let appBundleIdentifier = "com.vpogorelskiy.keep.dev"
        static let draftTimeout: TimeInterval = 20
    }
}

// MARK: - Private Methods

private extension AppIntentsUITests {
    @MainActor
    func runSiriIntent() async throws {
        guard #available(iOS 27.0, *) else { return XCTFail("setUp skips below iOS 27") }
        let intents = IntentDefinitions(bundleIdentifier: Constants.appBundleIdentifier).intents
        try await intents["LogExpenseVoiceIntent"]
            .makeIntent(noteText: "Coffee \(Constants.siriAmount)")
            .run()
    }

    /// With the parameters Wallet's shortcut binds.
    @MainActor
    func runApplePayIntent() async throws {
        guard #available(iOS 27.0, *) else { return XCTFail("setUp skips below iOS 27") }
        let intents = IntentDefinitions(bundleIdentifier: Constants.appBundleIdentifier).intents
        try await intents["LogWalletPaymentIntent"]
            .makeIntent(amountText: "$\(Constants.applePayAmount)", merchant: "Lidl", card: "DebitMastercard")
            .run()
    }

    func killApp() {
        app.terminate()
        XCTAssertEqual(app.state, .notRunning)
    }

    func assertDraftIsListed(amount: String) {
        tapTab(UITestIdentifiers.TabBar.transactions)
        _ = waitFor(UITestIdentifiers.Transactions.row(amount: amount), timeout: Constants.draftTimeout)
    }
}
