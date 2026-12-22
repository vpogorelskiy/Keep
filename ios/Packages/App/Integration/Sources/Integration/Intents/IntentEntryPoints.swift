import CoreDomain
import FactoryKit
import VoiceInput
import VoiceInputApi
import WalletPayments

/// What the app's App Intents call: Siri voice entries (ADR 0036) and Apple Pay payments (ADR 0046). The
/// intents live in the app target and don't see the features behind them.
@MainActor
public enum IntentEntryPoints {
    // MARK: - Public Methods

    /// Queues what the user told Siri, saves it as a draft and returns Siri's answer.
    public static func saveVoiceEntry(
        text: String,
        overrides: VoiceEntryOverrides
    ) async -> String {
        PlatformBackends.install()
        return await Container.shared.siriVoiceEntryRunner().run(text: text, overrides: overrides).text
    }

    /// Siri's question for the transaction; `type` is the shortcut's type, nil for the general one.
    public static func voicePrompt(for type: TransactionType?) -> String {
        PlatformBackends.install()
        return Container.shared.siriVoicePrompts().takePrompt(for: type)
    }

    /// Saves a Wallet payment as a draft. Throws when the draft can't be stored.
    public static func logWalletPayment(
        amountText: String?,
        merchant: String?,
        card: String?
    ) async throws {
        PlatformBackends.install()
        let payment = WalletPayment(amountText: amountText, merchant: merchant, card: card)
        _ = try await Container.shared.walletPaymentRunner().run(payment)
    }
}
