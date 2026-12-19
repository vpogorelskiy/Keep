import Assets
import Foundation

public extension Strings {
    /// Localized strings for Apple Pay payments logged from Wallet.
    enum WalletPayments {
        /// The note of a draft logged from an Apple Pay payment. `details` is what Wallet sent, joined
        /// with ", ": the card's name, the amount as paid and the merchant, e.g.
        /// "DebitMastercard, RSD 580.00, Lidl".
        static func note(_ details: String) -> String {
            String(
                format: String(
                    localized: "walletPayments.note",
                    defaultValue: "Apple Pay: %@",
                    bundle: .module
                ),
                details
            )
        }

        static let notificationTitle = String(
            localized: "walletPayments.notification.title",
            defaultValue: "Apple Pay",
            bundle: .module
        )

        static let notificationAmountUnreadable = String(
            localized: "walletPayments.notification.amountUnreadable",
            defaultValue: "Amount not recognized. Tap to add it.",
            bundle: .module
        )

        static let notificationNoAccount = String(
            localized: "walletPayments.notification.noAccount",
            defaultValue: "No account to add it to. Tap to choose one.",
            bundle: .module
        )

        static let notificationNoRate = String(
            localized: "walletPayments.notification.noRate",
            defaultValue: "No exchange rate for this currency. Tap to add the amount.",
            bundle: .module
        )

        /// Shown by Shortcuts when a payment's draft can't be stored. `details` is what Wallet sent,
        /// like "DebitMastercard, RSD 580.00, Lidl".
        static func notSaved(_ details: String) -> String {
            String(
                format: String(
                    localized: "walletPayments.error.notSaved",
                    defaultValue: "Payment not saved in {appName}: %@. Add it by hand.",
                    bundle: .module
                ).resolvingAppName(),
                details
            )
        }

        // MARK: - Settings › Apple Pay

        static let title = String(
            localized: "walletPayments.setup.title",
            defaultValue: "Apple Pay",
            bundle: .module
        )

        static let intro = String(
            localized: "walletPayments.setup.intro",
            defaultValue: "Pay with Apple Pay in a store, and the payment appears in {appName} as a draft to review, even when {appName} is closed.",
            bundle: .module
        ).resolvingAppName()

        static let sectionSetUp = String(
            localized: "walletPayments.setup.section.setUp",
            defaultValue: "Set up",
            bundle: .module
        )

        static let sectionCards = String(
            localized: "walletPayments.setup.section.cards",
            defaultValue: "Cards",
            bundle: .module
        )

        static let stepAddShortcut = String(
            localized: "walletPayments.setup.step.addShortcut",
            defaultValue: "Add the shortcut",
            bundle: .module
        )

        static let stepAddShortcutDetail = String(
            localized: "walletPayments.setup.step.addShortcut.detail",
            defaultValue: "Installs the {appName} shortcut and its Wallet automation.",
            bundle: .module
        ).resolvingAppName()

        static let stepTestShortcut = String(
            localized: "walletPayments.setup.step.testShortcut",
            defaultValue: "Run the shortcut manually",
            bundle: .module
        )

        static let stepTestShortcutDetail = String(
            localized: "walletPayments.setup.step.testShortcut.detail",
            defaultValue: "In Shortcuts, tap the {appName} shortcut once and allow it. Until then, payments aren't logged.",
            bundle: .module
        ).resolvingAppName()

        static let stepTurnOnAutomation = String(
            localized: "walletPayments.setup.step.turnOnAutomation",
            defaultValue: "Turn on the automation",
            bundle: .module
        )

        static let stepTurnOnAutomationDetail = String(
            localized: "walletPayments.setup.step.turnOnAutomation.detail",
            defaultValue: "In Shortcuts › Automation, turn on the {appName} automation.",
            bundle: .module
        ).resolvingAppName()

        static let stepAllowNotifications = String(
            localized: "walletPayments.setup.step.allowNotifications",
            defaultValue: "Allow notifications",
            bundle: .module
        )

        static let stepAllowNotificationsDetail = String(
            localized: "walletPayments.setup.step.allowNotifications.detail",
            defaultValue: "Get a notification for each logged payment.",
            bundle: .module
        )

        static let stepFirstPayment = String(
            localized: "walletPayments.setup.step.firstPayment",
            defaultValue: "First payment logged",
            bundle: .module
        )

        static let stepFirstPaymentDetail = String(
            localized: "walletPayments.setup.step.firstPayment.detail",
            defaultValue: "Pay with Apple Pay in a store.",
            bundle: .module
        )

        static let buttonAdd = String(
            localized: "walletPayments.setup.button.add",
            defaultValue: "Add",
            bundle: .module
        )

        static let buttonOpen = String(
            localized: "walletPayments.setup.button.open",
            defaultValue: "Open",
            bundle: .module
        )

        static let buttonAddAgain = String(
            localized: "walletPayments.setup.button.addAgain",
            defaultValue: "Add Again",
            bundle: .module
        )

        static let buttonOpenAgain = String(
            localized: "walletPayments.setup.button.openAgain",
            defaultValue: "Open Again",
            bundle: .module
        )

        static let buttonAllow = String(
            localized: "walletPayments.setup.button.allow",
            defaultValue: "Allow",
            bundle: .module
        )

        static let footerSetUp = String(
            localized: "walletPayments.setup.footer",
            defaultValue: "Only in-store payments are logged, not online or in-app ones.",
            bundle: .module
        )

        static let footerCards = String(
            localized: "walletPayments.setup.cards.footer",
            defaultValue: "Payments with a card go to the selected account. Wallet may show card names that differ from the ones in this app, so each card needs to be assigned manually.",
            bundle: .module
        )

        static let defaultAccount = String(
            localized: "walletPayments.setup.cards.defaultAccount",
            defaultValue: "Default account",
            bundle: .module
        )

        static let stepDone = String(
            localized: "walletPayments.setup.step.done",
            defaultValue: "Done",
            bundle: .module
        )

        static let stepToDo = String(
            localized: "walletPayments.setup.step.toDo",
            defaultValue: "Not done",
            bundle: .module
        )

        // MARK: - Merchants

        static let merchantsTitle = String(
            localized: "walletPayments.merchants.title",
            defaultValue: "Merchants",
            bundle: .module
        )

        static let footerMerchants = String(
            localized: "walletPayments.setup.merchants.footer",
            defaultValue: "{appName} fills in the category you last confirmed for each merchant. Shared with everyone in this space.",
            bundle: .module
        ).resolvingAppName()

        static let merchantsFooter = String(
            localized: "walletPayments.merchants.footer",
            defaultValue: "Swipe left to remove a merchant. {appName} learns it again the next time you confirm a payment there.",
            bundle: .module
        ).resolvingAppName()

        static let merchantNoCategory = String(
            localized: "walletPayments.merchants.noCategory",
            defaultValue: "No category",
            bundle: .module
        )

        static let merchantsEmptyTitle = String(
            localized: "walletPayments.merchants.empty.title",
            defaultValue: "No merchants yet",
            bundle: .module
        )

        static let merchantsEmptyMessage = String(
            localized: "walletPayments.merchants.empty.message",
            defaultValue: "Confirm an Apple Pay payment with a category, and {appName} fills it in the next time you pay there.",
            bundle: .module
        ).resolvingAppName()

        static let merchantChangeFailed = String(
            localized: "walletPayments.merchants.changeFailed",
            defaultValue: "Couldn't change the category",
            bundle: .module
        )

        static let merchantDeleteFailed = String(
            localized: "walletPayments.merchants.deleteFailed",
            defaultValue: "Couldn't remove the merchant",
            bundle: .module
        )
    }
}
