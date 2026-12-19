import AppIntents
import Foundation

/// The phrases Siri listens for. Each phrase must contain the app name and no free text (an App
/// Shortcut phrase can't hold a `String` parameter), so Siri asks for the transaction in a second
/// turn (ADR 0036). The English phrases are the keys of `AppShortcuts.xcstrings`, which gives every
/// app locale its own set of phrases.
struct KeepAppShortcutsProvider: AppShortcutsProvider {
    @AppShortcutsBuilder
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogTransactionVoiceIntent(),
            phrases: [
                "Add a transaction in \(.applicationName)",
                "\(.applicationName) add transaction",
                "Record in \(.applicationName)"
            ],
            shortTitle: LocalizedStringResource("voiceInput.shortcut.transaction.title"),
            systemImageName: "waveform"
        )
        AppShortcut(
            intent: LogExpenseVoiceIntent(),
            phrases: [
                "Add expense in \(.applicationName)",
                "I spent in \(.applicationName)",
                "\(.applicationName) spending"
            ],
            shortTitle: LocalizedStringResource("voiceInput.shortcut.expense.title"),
            systemImageName: "minus.circle"
        )
        AppShortcut(
            intent: LogIncomeVoiceIntent(),
            phrases: [
                "Add income in \(.applicationName)",
                "I received in \(.applicationName)",
                "\(.applicationName) income"
            ],
            shortTitle: LocalizedStringResource("voiceInput.shortcut.income.title"),
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: LogTransferVoiceIntent(),
            phrases: [
                "Add transfer in \(.applicationName)",
                "Transfer in \(.applicationName)",
                "\(.applicationName) transfer"
            ],
            shortTitle: LocalizedStringResource("voiceInput.shortcut.transfer.title"),
            systemImageName: "arrow.left.arrow.right"
        )
    }
}
