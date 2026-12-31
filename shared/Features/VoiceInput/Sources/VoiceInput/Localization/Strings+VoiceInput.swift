import Foundation
import Assets

extension Strings {
    /// Localized strings for voice input (transaction by voice).
    public enum VoiceInput {
        /// The status line while recording. `elapsed` is like "0:04".
        public static func listening(elapsed: String) -> String {
            String(
                format: String(
                    localized: "voiceInput.status.listening",
                    defaultValue: "Listening · %@",
                    bundle: .module
                ),
                elapsed
            )
        }

        public static let listeningAnnouncement = String(
            localized: "voiceInput.announcement.listening",
            defaultValue: "Listening",
            bundle: .module
        )

        public static let understanding = String(
            localized: "voiceInput.status.understanding",
            defaultValue: "Understanding…",
            bundle: .module
        )

        public static let didntCatchTitle = String(
            localized: "voiceInput.noSpeech.title",
            defaultValue: "Didn’t catch that",
            bundle: .module
        )

        public static let didntCatchMessage = String(
            localized: "voiceInput.noSpeech.message",
            defaultValue: "Try saying something like “Coffee, four fifty”.",
            bundle: .module
        )

        public static let permissionTitle = String(
            localized: "voiceInput.unavailable.permission.title",
            defaultValue: "Voice input needs access",
            bundle: .module
        )

        public static let permissionMessage = String(
            localized: "voiceInput.unavailable.permission.message",
            defaultValue: "Allow Microphone and Speech Recognition for {appName} in Settings.",
            bundle: .module
        ).resolvingAppName()

        /// ``permissionMessage`` for Android, where recognizing speech needs no permission of its own.
        public static let microphonePermissionMessage = String(
            localized: "voiceInput.unavailable.permission.message.microphone",
            defaultValue: "Allow Microphone for {appName} in Settings.",
            bundle: .module
        ).resolvingAppName()

        public static let openSettings = String(
            localized: "voiceInput.unavailable.openSettings",
            defaultValue: "Open Settings",
            bundle: .module
        )

        public static let recognizerUnavailableTitle = String(
            localized: "voiceInput.unavailable.recognizer.title",
            defaultValue: "Can’t recognize speech right now",
            bundle: .module
        )

        public static let recognizerUnavailableMessage = String(
            localized: "voiceInput.unavailable.recognizer.message",
            defaultValue: "This language may need an internet connection. Check your connection and try again.",
            bundle: .module
        )

        public static let audioUnavailableTitle = String(
            localized: "voiceInput.unavailable.audio.title",
            defaultValue: "Can’t use the microphone",
            bundle: .module
        )

        public static let audioUnavailableMessage = String(
            localized: "voiceInput.unavailable.audio.message",
            defaultValue: "Another app may be using it. Try again in a moment.",
            bundle: .module
        )

        public static let noDefaultAccount = String(
            localized: "voiceInput.noDefaultAccount",
            defaultValue: "No default account. Please add an account first.",
            bundle: .module
        )

        public static let siriDraftSaved = String(
            localized: "voiceInput.siri.draftSaved",
            defaultValue: "Draft transaction saved.",
            bundle: .module
        )

        /// Siri's answer when the draft was saved in time. `summary` is like "$20.00 · Groceries · Card".
        public static func siriDraftSaved(summary: String) -> String {
            String(
                format: String(
                    localized: "voiceInput.siri.draftSavedSummary",
                    defaultValue: "Draft saved: %@",
                    bundle: .module
                ),
                summary
            )
        }

        public static let siriAcceptedNotify = String(
            localized: "voiceInput.siri.acceptedNotify",
            defaultValue: "Got it. I’ll let you know when the draft is saved.",
            bundle: .module
        )

        public static let siriAcceptedOpenApp = String(
            localized: "voiceInput.siri.acceptedOpenApp",
            defaultValue: "Got it. The draft will appear in {appName}.",
            bundle: .module
        ).resolvingAppName()

        public static let siriNotSaved = String(
            localized: "voiceInput.siri.notSaved",
            defaultValue: "Couldn’t save the draft. Open {appName} and add it there.",
            bundle: .module
        ).resolvingAppName()

        public static let siriNotificationSavedTitle = String(
            localized: "voiceInput.siri.notification.savedTitle",
            defaultValue: "Draft saved",
            bundle: .module
        )

        public static let siriNotificationNotSavedTitle = String(
            localized: "voiceInput.siri.notification.notSavedTitle",
            defaultValue: "Draft not saved",
            bundle: .module
        )

        /// Siri's question after the general shortcut phrase.
        public static let siriPromptAny = String(
            localized: "voiceInput.siri.prompt.any",
            defaultValue: "What should I record?",
            bundle: .module
        )

        /// Siri's question after an expense shortcut phrase.
        public static let siriPromptExpense = String(
            localized: "voiceInput.siri.prompt.expense",
            defaultValue: "What did you spend?",
            bundle: .module
        )

        /// Siri's question after an income shortcut phrase.
        public static let siriPromptIncome = String(
            localized: "voiceInput.siri.prompt.income",
            defaultValue: "What did you receive?",
            bundle: .module
        )

        /// Siri's question after a transfer shortcut phrase.
        public static let siriPromptTransfer = String(
            localized: "voiceInput.siri.prompt.transfer",
            defaultValue: "What transfer should I record?",
            bundle: .module
        )

        public static let siriPromptExampleExpense = String(
            localized: "voiceInput.siri.prompt.example.expense",
            defaultValue: "20 dollars on groceries",
            bundle: .module
        )

        public static let siriPromptExampleIncome = String(
            localized: "voiceInput.siri.prompt.example.income",
            defaultValue: "salary 3,000 to my card",
            bundle: .module
        )

        public static let siriPromptExampleTransfer = String(
            localized: "voiceInput.siri.prompt.example.transfer",
            defaultValue: "500 from my debit card to savings",
            bundle: .module
        )

        /// Siri's question with an example of what to say, for the first few Siri entries.
        public static func siriPromptWithExample(
            question: String,
            example: String
        ) -> String {
            String(
                format: String(
                    localized: "voiceInput.siri.prompt.withExample",
                    defaultValue: "%1$@ For example: %2$@",
                    bundle: .module
                ),
                question,
                example
            )
        }

        /// The note of a draft saved from Siri: what the user said, marked as coming from Siri.
        public static func siriNote(_ transcript: String) -> String {
            String(
                format: String(
                    localized: "voiceInput.note.siri",
                    defaultValue: "Siri: %@",
                    bundle: .module
                ),
                transcript
            )
        }

        /// The note of a transaction filled in by the in-app voice sheet: what the user said, marked as voice.
        public static func voiceNote(_ transcript: String) -> String {
            String(
                format: String(
                    localized: "voiceInput.note.voice",
                    defaultValue: "Voice: %@",
                    bundle: .module
                ),
                transcript
            )
        }

        /// What the user said, in quotation marks.
        public static func quoted(_ text: String) -> String {
            String(
                format: String(
                    localized: "voiceInput.siri.quoted",
                    defaultValue: "“%@”",
                    bundle: .module
                ),
                text
            )
        }

        // MARK: - Recognition keywords (space-separated words for voice parsing)

        /// Words that indicate an income transaction (e.g. "income salary received revenue").
        public static let keywordsIncome = String(
            localized: "voiceInput.keywords.income",
            defaultValue: "income salary received revenue",
            bundle: .module
        )

        /// Words that indicate an expense transaction (e.g. "expense spent payment purchase cost").
        public static let keywordsExpense = String(
            localized: "voiceInput.keywords.expense",
            defaultValue: "expense spent payment purchase cost",
            bundle: .module
        )

        /// Words that indicate a transfer (e.g. "transfer").
        public static let keywordsTransfer = String(
            localized: "voiceInput.keywords.transfer",
            defaultValue: "transfer",
            bundle: .module
        )

        /// Words/symbols that indicate a negative amount (e.g. "minus -").
        public static let keywordsNegativeAmount = String(
            localized: "voiceInput.keywords.negativeAmount",
            defaultValue: "minus -",
            bundle: .module
        )
    }
}
