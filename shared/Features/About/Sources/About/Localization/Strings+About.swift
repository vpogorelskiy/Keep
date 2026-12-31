import Assets
import Foundation

public extension Strings {
    /// Localized strings of the About feature.
    enum About {
        public static let title = String(
            localized: "about.title",
            defaultValue: "About",
            bundle: .module
        )

        /// "Version 1.4 (212)": the argument is the version and build.
        public static let versionFormat = String(
            localized: "about.version",
            defaultValue: "Version %@",
            bundle: .module
        )

        public static let shareUsageStatistics = String(
            localized: "about.share_usage_statistics",
            defaultValue: "Share usage statistics",
            bundle: .module
        )

        public static let shareUsageStatisticsFootnote = String(
            localized: "about.share_usage_statistics_footnote",
            defaultValue: "Anonymous usage statistics and crash reports. They never include amounts, descriptions or names.",
            bundle: .module
        )

        public static let supportSection = String(
            localized: "about.section.support",
            defaultValue: "Support",
            bundle: .module
        )

        public static let contactUs = String(
            localized: "about.contact_us",
            defaultValue: "Contact us",
            bundle: .module
        )

        /// About › Support: opens the donation sheet.
        public static let supportApp = String(
            localized: "about.support_app",
            defaultValue: "Support {appName}",
            bundle: .module
        ).resolvingAppName()

        public static let shareApp = String(
            localized: "about.share_app",
            defaultValue: "Share {appName}",
            bundle: .module
        ).resolvingAppName()

        public static let legalSection = String(
            localized: "about.section.legal",
            defaultValue: "Legal",
            bundle: .module
        )

        public static let privacyPolicy = String(
            localized: "about.privacy_policy",
            defaultValue: "Privacy policy",
            bundle: .module
        )

        public static let termsOfUse = String(
            localized: "about.terms_of_use",
            defaultValue: "Terms of use",
            bundle: .module
        )

        public static let acknowledgementsSection = String(
            localized: "about.section.acknowledgements",
            defaultValue: "Acknowledgements",
            bundle: .module
        )

        public static let icons8Title = String(
            localized: "about.icons8_title",
            defaultValue: "Icons by Icons8",
            bundle: .module
        )

        public static let icons8Subtitle = String(
            localized: "about.icons8_subtitle",
            defaultValue: "Category and account icons · icons8.com",
            bundle: .module
        )

        public static let openSourceLibraries = String(
            localized: "about.open_source_libraries",
            defaultValue: "Open-source libraries",
            bundle: .module
        )

        public static let opensInBrowserHint = String(
            localized: "about.opens_in_browser",
            defaultValue: "Opens in the browser",
            bundle: .module
        )

        public static let emailCopied = String(
            localized: "about.email_copied",
            defaultValue: "Email address copied",
            bundle: .module
        )

        public static let emailSubject = String(
            localized: "about.email_subject",
            defaultValue: "{appName} support",
            bundle: .module
        ).resolvingAppName()
    }
}
