#if canImport(FoundationModels)
import CoreDomain
import Foundation
import FoundationModels

@available(iOS 26.0, *)
@Generable
enum VoiceTransactionKind: String {
    case expense
    case income
    case transfer
}

@available(iOS 26.0, *)
@Generable
struct VoiceTransactionFields {
    @Guide(description: "expense unless the user clearly received money or moved it between their own accounts.")
    var type: VoiceTransactionKind?

    @Guide(description: "The money amount as plain digits with a dot, like 4.50. Empty if no amount was said.")
    var amount: String?

    @Guide(description: "For a transfer between different currencies: the amount received, as plain digits. Otherwise empty.")
    var toAmount: String?

    @Guide(description: "Exactly one name from the accounts list, or empty.")
    var accountName: String?

    @Guide(description: "For a transfer: exactly one name from the accounts list that receives the money, or empty.")
    var toAccountName: String?

    @Guide(description: "Exactly one name from the categories list that fits, or empty.")
    var categoryName: String?

    @Guide(description: "How many days ago it happened: 1 for yesterday. Empty when no day was said.")
    var daysAgo: Int?

    @Guide(description: "Names copied exactly from the tags list that the user mentioned. Empty if none.")
    var tags: [String]
}

/// Apple's on-device language model, for iOS 26+ devices with Apple Intelligence.
@available(iOS 26.0, *)
struct FoundationModelsVoiceInterpreter: VoiceLanguageModelInterpreting {
    // MARK: - Public Methods

    func isAvailable(for locale: Locale) -> Bool {
        let model = SystemLanguageModel.default
        return model.isAvailable && model.supportsLocale(locale)
    }

    func interpret(
        _ transcript: String,
        context: VoiceInterpretationContext
    ) async throws -> VoiceTransactionInterpretation {
        let session = LanguageModelSession(instructions: Constants.instructions)
        let response = try await session.respond(
            to: prompt(transcript: transcript, context: context),
            generating: VoiceTransactionFields.self,
            options: GenerationOptions(temperature: Constants.temperature)
        )
        return output(from: response.content).resolved(transcript: transcript, context: context)
    }

    // MARK: - Constants

    private enum Constants {
        static let temperature = 0.0
        static let instructions = """
        You read one spoken sentence about money and fill in the fields of a single transaction. \
        The sentence can be in any language. Use only what was said and leave the rest empty. \
        Spoken prices: "four fifty" is 4.50, "twelve" is 12. \
        If several items with prices are mentioned, add them up into one amount. \
        Numbers that aren't prices, such as card numbers or dates, are not amounts. \
        Accounts, categories and tags must be copied exactly from the given lists. Never make up a name.
        """
    }
}

// MARK: - Private Methods

@available(iOS 26.0, *)
private extension FoundationModelsVoiceInterpreter {
    func prompt(
        transcript: String,
        context: VoiceInterpretationContext
    ) -> String {
        let expense = context.categories.filter { $0.type.transactionType == .expense }.map(\.name)
        let income = context.categories.filter { $0.type.transactionType == .income }.map(\.name)
        let type = context.expectedType.map { "Type (already chosen by the user): \($0.rawValue)\n" } ?? ""
        return """
        \(type)Accounts: \(list(context.accounts.map(\.name)))
        Expense categories: \(list(expense))
        Income categories: \(list(income))
        Tags: \(list(context.tags))
        Sentence: \(SpokenAmountText.joiningDigitGroups(transcript))
        """
    }

    func list(_ names: [String]) -> String {
        names.joined(separator: "; ")
    }

    func output(from fields: VoiceTransactionFields) -> VoiceLanguageModelOutput {
        VoiceLanguageModelOutput(
            type: fields.type.flatMap { TransactionType(rawValue: $0.rawValue) },
            amount: fields.amount,
            toAmount: fields.toAmount,
            accountName: fields.accountName,
            toAccountName: fields.toAccountName,
            categoryName: fields.categoryName,
            daysAgo: fields.daysAgo,
            tags: fields.tags
        )
    }
}
#endif
