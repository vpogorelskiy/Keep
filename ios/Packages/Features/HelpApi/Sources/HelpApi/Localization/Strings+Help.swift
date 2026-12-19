import Assets
import Foundation

public extension Strings {
    /// Localized strings for the tips and, later, Help.
    enum Help {
        // MARK: - Hold + to speak tip

        public static let holdToSpeakTitle = String(
            localized: "help.tip.hold_to_speak.title",
            defaultValue: "Hold + to speak",
            bundle: .module
        )

        public static let holdToSpeakMessage = String(
            localized: "help.tip.hold_to_speak.message",
            defaultValue: "Say what you spent, like “Coffee 4.50”, and the form fills itself in.",
            bundle: .module
        )

        // MARK: - Split a receipt tip

        public static let splitReceiptTitle = String(
            localized: "help.tip.split_receipt.title",
            defaultValue: "Split a receipt",
            bundle: .module
        )

        public static let splitReceiptMessage = String(
            localized: "help.tip.split_receipt.message",
            defaultValue: "Paid for several categories at once? Tap here to share the total between them.",
            bundle: .module
        )
    }
}
