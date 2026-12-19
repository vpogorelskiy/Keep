import AppIntents
import CoreDomain
import Foundation
import VoiceInputApi

/// The general voice intent: the type (expense, income, transfer) comes from what the user says,
/// as in the in-app voice sheet.
struct LogTransactionVoiceIntent: AppIntent {
    static var title: LocalizedStringResource = "voiceInput.intent.title"
    static var description = IntentDescription("voiceInput.intent.description")

    /// Asked for in `perform()`, so the question can depend on the shortcut and on how often it was asked.
    @Parameter(title: "voiceInput.intent.param.phrase")
    var noteText: String?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        var spoken = noteText
        if spoken == nil {
            spoken = try await $noteText.requestValue(VoiceTransactionVoiceIntentRunner.prompt(for: nil))
        }
        let dialog = await VoiceTransactionVoiceIntentRunner.run(
            noteText: spoken ?? "",
            overrides: VoiceEntryOverrides()
        )
        return .result(dialog: dialog)
    }
}

struct LogExpenseVoiceIntent: AppIntent {
    static var title: LocalizedStringResource = "voiceInput.intent.expense.title"
    static var description = IntentDescription("voiceInput.intent.expense.description")

    /// Asked for in `perform()`, so the question can depend on the shortcut and on how often it was asked.
    @Parameter(title: "voiceInput.intent.param.phrase")
    var noteText: String?

    @Parameter(title: "voiceInput.intent.param.amount")
    var amount: Double?

    @Parameter(title: "voiceInput.intent.param.category")
    var categoryName: String?

    @Parameter(title: "voiceInput.intent.param.account")
    var accountName: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Spent \(\.$amount) on \(\.$categoryName) from \(\.$accountName)") {
            \.$noteText
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        var spoken = noteText
        if spoken == nil {
            spoken = try await $noteText.requestValue(VoiceTransactionVoiceIntentRunner.prompt(for: .expense))
        }
        let dialog = await VoiceTransactionVoiceIntentRunner.run(
            noteText: spoken ?? "",
            overrides: VoiceEntryOverrides(
                amount: amount.flatMap(Amount.init(approximately:)),
                categoryName: categoryName,
                accountName: accountName,
                transactionType: .expense
            )
        )
        return .result(dialog: dialog)
    }
}

struct LogIncomeVoiceIntent: AppIntent {
    static var title: LocalizedStringResource = "voiceInput.intent.income.title"
    static var description = IntentDescription("voiceInput.intent.income.description")

    /// Asked for in `perform()`, so the question can depend on the shortcut and on how often it was asked.
    @Parameter(title: "voiceInput.intent.param.phrase")
    var noteText: String?

    @Parameter(title: "voiceInput.intent.param.amount")
    var amount: Double?

    @Parameter(title: "voiceInput.intent.param.category")
    var categoryName: String?

    @Parameter(title: "voiceInput.intent.param.account")
    var accountName: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Received \(\.$amount) for \(\.$categoryName) in \(\.$accountName)") {
            \.$noteText
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        var spoken = noteText
        if spoken == nil {
            spoken = try await $noteText.requestValue(VoiceTransactionVoiceIntentRunner.prompt(for: .income))
        }
        let dialog = await VoiceTransactionVoiceIntentRunner.run(
            noteText: spoken ?? "",
            overrides: VoiceEntryOverrides(
                amount: amount.flatMap(Amount.init(approximately:)),
                categoryName: categoryName,
                accountName: accountName,
                transactionType: .income
            )
        )
        return .result(dialog: dialog)
    }
}

struct LogTransferVoiceIntent: AppIntent {
    static var title: LocalizedStringResource = "voiceInput.intent.transfer.title"
    static var description = IntentDescription("voiceInput.intent.transfer.description")

    /// Asked for in `perform()`, so the question can depend on the shortcut and on how often it was asked.
    @Parameter(title: "voiceInput.intent.param.phrase")
    var noteText: String?

    @Parameter(title: "voiceInput.intent.param.amount")
    var amount: Double?

    @Parameter(title: "voiceInput.intent.param.category")
    var categoryName: String?

    @Parameter(title: "voiceInput.intent.param.fromAccount")
    var fromAccountName: String?

    @Parameter(title: "voiceInput.intent.param.toAccount")
    var toAccountName: String?

    static var parameterSummary: some ParameterSummary {
        Summary(
            "Transfer \(\.$amount) from \(\.$fromAccountName) to \(\.$toAccountName)"
        ) {
            \.$noteText
            \.$categoryName
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        var spoken = noteText
        if spoken == nil {
            spoken = try await $noteText.requestValue(VoiceTransactionVoiceIntentRunner.prompt(for: .transfer))
        }
        let dialog = await VoiceTransactionVoiceIntentRunner.run(
            noteText: spoken ?? "",
            overrides: VoiceEntryOverrides(
                amount: amount.flatMap(Amount.init(approximately:)),
                categoryName: categoryName,
                accountName: fromAccountName,
                toAccountName: toAccountName,
                transactionType: .transfer
            )
        )
        return .result(dialog: dialog)
    }
}
