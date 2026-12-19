import AppIntents
import CoreDomain
import Foundation
import Integration
import VoiceInputApi

/// Runs while App lock is on: these intents only add drafts and reply "draft saved", revealing no data.
///
/// An intent that reads data (balances, transactions) must set
/// `authenticationPolicy = .requiresAuthentication` instead (ADR 0036).
enum VoiceTransactionVoiceIntentRunner {
    /// Queues what the user told Siri, saves it as a draft and returns Siri's answer (ADR 0036).
    @MainActor
    static func run(
        noteText: String,
        overrides: VoiceEntryOverrides
    ) async -> IntentDialog {
        IntentDialog(stringLiteral: await IntentEntryPoints.saveVoiceEntry(text: noteText, overrides: overrides))
    }

    /// Siri's question for the transaction: with an example the first few times, then short.
    ///
    /// `type` is the shortcut's type, `nil` for the general shortcut.
    @MainActor
    static func prompt(for type: TransactionType?) -> IntentDialog {
        IntentDialog(stringLiteral: IntentEntryPoints.voicePrompt(for: type))
    }
}
