import Assets
import Foundation

extension Strings {
    /// The donation sheet's and the support card's strings. The UI says "tip": see ADR 0045.
    public enum Monetization {
        public static let title = String(
            localized: "monetization.donation.title",
            defaultValue: "Support {appName}",
            bundle: .module
        ).resolvingAppName()

        public static let subtitle = String(
            localized: "monetization.donation.subtitle",
            defaultValue: "{appName} is free, without ads or paid features. If you like it, your support will help make it better.",
            bundle: .module
        ).resolvingAppName()

        public static let tierOne = String(
            localized: "monetization.donation.tier.one",
            defaultValue: "Small tip",
            bundle: .module
        )

        public static let tierTen = String(
            localized: "monetization.donation.tier.ten",
            defaultValue: "Helpful tip",
            bundle: .module
        )

        public static let tierTwentyFive = String(
            localized: "monetization.donation.tier.twentyFive",
            defaultValue: "Big thanks",
            bundle: .module
        )

        public static let customSection = String(
            localized: "monetization.donation.custom_section",
            defaultValue: "Choose amount",
            bundle: .module
        )

        public static let customTitle = String(
            localized: "monetization.donation.custom_title",
            defaultValue: "Your tip",
            bundle: .module
        )

        public static func customDetail(price: String, count: Int) -> String {
            format("monetization.donation.custom_detail", "%1$@ × %2$lld", price, count)
        }

        public static let quantityLabel = String(
            localized: "monetization.donation.quantity_label",
            defaultValue: "Number of tips",
            bundle: .module
        )

        public static func tipButton(_ total: String) -> String {
            format("monetization.donation.tip_button", "Tip %@", total)
        }

        public static let tipButtonNoPrice = String(
            localized: "monetization.donation.tip_button_no_price",
            defaultValue: "Tip",
            bundle: .module
        )

        public static let footnote = String(
            localized: "monetization.donation.footnote",
            defaultValue: "Tips are one-time purchases. They don’t unlock anything; every feature stays free.",
            bundle: .module
        )

        public static let pendingTitle = String(
            localized: "monetization.donation.pending_title",
            defaultValue: "Waiting for approval",
            bundle: .module
        )

        public static let pendingMessage = String(
            localized: "monetization.donation.pending_message",
            defaultValue: "Your tip goes through once it’s approved.",
            bundle: .module
        )

        public static let failedTitle = String(
            localized: "monetization.donation.failed_title",
            defaultValue: "The tip didn’t go through",
            bundle: .module
        )

        public static let failedMessage = String(
            localized: "monetization.donation.failed_message",
            defaultValue: "Nothing was charged. Try again.",
            bundle: .module
        )

        public static let unavailableTitle = String(
            localized: "monetization.donation.unavailable_title",
            defaultValue: "Tips aren’t available right now",
            bundle: .module
        )

        public static let unavailableMessage = String(
            localized: "monetization.donation.unavailable_message",
            defaultValue: "Check your connection and try again.",
            bundle: .module
        )

        public static let thankYouTitle = String(
            localized: "monetization.donation.thank_you_title",
            defaultValue: "Thank you!",
            bundle: .module
        )

        public static let thankYouMessage = String(
            localized: "monetization.donation.thank_you_message",
            defaultValue: "Your support helps development of {appName}.",
            bundle: .module
        ).resolvingAppName()

        // MARK: - Support card (Overview)

        public static let supportCardTitle = String(
            localized: "monetization.support_card.title",
            defaultValue: "Enjoying {appName}?",
            bundle: .module
        ).resolvingAppName()

        public static let supportCardMessage = String(
            localized: "monetization.support_card.message",
            defaultValue: "{appName} is free and has no ads. If it helps you, you can leave a tip.",
            bundle: .module
        ).resolvingAppName()
    }
}

private extension Strings.Monetization {
    static func format(
        _ key: StaticString,
        _ defaultValue: String.LocalizationValue,
        _ arguments: CVarArg...
    ) -> String {
        String(format: String(localized: key, defaultValue: defaultValue, bundle: .module), arguments: arguments)
    }
}
