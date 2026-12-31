import Assets
import Foundation

public extension Strings {
    /// Localized strings for the first-launch intro (IntroGuide).
    enum IntroGuide {
        // MARK: - Usage statistics step

        public static let analyticsConsentTitle = String(
            localized: "introguide.analytics_consent.title",
            defaultValue: "Help improve {appName}",
            bundle: .module
        ).resolvingAppName()

        public static let analyticsConsentBody = String(
            localized: "introguide.analytics_consent.body",
            defaultValue: "Share anonymous usage statistics and crash reports. They show which features people use and where the app breaks.",
            bundle: .module
        )

        public static let analyticsConsentItemUsage = String(
            localized: "introguide.analytics_consent.item_usage",
            defaultValue: "Screens and features usage",
            bundle: .module
        )

        public static let analyticsConsentItemCrashes = String(
            localized: "introguide.analytics_consent.item_crashes",
            defaultValue: "Crash reports",
            bundle: .module
        )

        public static let analyticsConsentItemNever = String(
            localized: "introguide.analytics_consent.item_never",
            defaultValue: "No amounts, descriptions or names",
            bundle: .module
        )

        public static let analyticsConsentFootnote = String(
            localized: "introguide.analytics_consent.footnote",
            defaultValue: "You can change this any time in Settings › About.",
            bundle: .module
        )

        public static let analyticsConsentShare = String(
            localized: "introguide.analytics_consent.share",
            defaultValue: "Share",
            bundle: .module
        )

        public static let analyticsConsentNotNow = String(
            localized: "introguide.analytics_consent.not_now",
            defaultValue: "Not now",
            bundle: .module
        )
    }
}
