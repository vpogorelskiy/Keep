import AppIntents
import Foundation
import Integration

/// Receives Wallet's transaction trigger (ADR 0046).
///
/// The shared shortcut binds Wallet's Amount, Merchant and Card or Pass to these parameters as text, and its
/// automation runs the intent after every in-store payment. The payment becomes a local draft and Keep
/// notifies the user.
///
/// **Published shortcut links bind this type's name and its parameter keys** (`amountText`,
/// `merchant`, `card`). Never rename them: every installed shortcut would stop working.
///
/// Runs while App lock is on: it only adds a draft and reveals no data (like the Siri intents, ADR 0036).
/// Not an App Shortcut: App Shortcuts can't take Wallet's output.
struct LogWalletPaymentIntent: AppIntent {
    // MARK: - Public Variables

    static var title: LocalizedStringResource = "walletPayment.intent.title"
    static var description = IntentDescription("walletPayment.intent.description")
    static var openAppWhenRun = false

    static var parameterSummary: some ParameterSummary {
        Summary("Log \(\.$amountText) at \(\.$merchant) with \(\.$card)")
    }

    /// Wallet's Amount as text, like `580\u{A0}RSD` (a numeric parameter stays empty).
    @Parameter(title: "walletPayment.intent.param.amount")
    var amountText: String?

    @Parameter(title: "walletPayment.intent.param.merchant")
    var merchant: String?

    @Parameter(title: "walletPayment.intent.param.card")
    var card: String?

    // MARK: - Public Methods

    /// Answers nothing (`.result()`): Keep's notification is the feedback, and a dialog would show as
    /// a second banner. The run the user starts by hand while setting up has no values and
    /// only records the setup check. A draft that can't be stored throws, so Shortcuts shows the
    /// message and the user can add the payment by hand.
    @MainActor
    func perform() async throws -> some IntentResult {
        try await IntentEntryPoints.logWalletPayment(amountText: amountText, merchant: merchant, card: card)
        return .result()
    }
}
