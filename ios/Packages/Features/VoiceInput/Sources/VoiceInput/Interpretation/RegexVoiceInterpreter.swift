import Analytics
import CoreDomain
import Foundation

/// The keyword parser: works everywhere, understands less than the language model.
public struct RegexVoiceInterpreter {
    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    public func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext,
        parser: AnalyticsVoiceParser = .regex
    ) -> VoiceTransactionInterpretation {
        let parsed = VoiceTransactionParser.parse(
            text: transcript,
            accounts: context.accounts,
            categories: context.categories,
            locale: context.locale
        )
        let type = context.expectedType ?? parsed.transactionType
        let isTransfer = type == .transfer
        return VoiceTransactionInterpretation(
            type: type,
            // Only the first number: a regex can't tell a second price from a card number or a date.
            amount: parsed.amount?.magnitude,
            toAmount: isTransfer ? parsed.toAmount?.magnitude : nil,
            accountId: parsed.accountId,
            toAccountId: isTransfer ? parsed.toAccountId : nil,
            categoryId: isTransfer ? nil : parsed.categoryId,
            date: nil,
            tags: VoiceTransactionParser.matchedTags(in: transcript, tags: context.tags),
            transcript: transcript.trimmingCharacters(in: .whitespacesAndNewlines),
            parser: parser
        )
    }
}

extension RegexVoiceInterpreter: VoiceTransactionInterpreting {
    public func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async -> VoiceTransactionInterpretation {
        interpret(transcript, context: context, parser: .regex)
    }
}
