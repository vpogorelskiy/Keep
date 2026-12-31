import Foundation
import Assets

extension Strings {
    public enum Settings {
        public static let title = String(
            localized: "settings.title",
            defaultValue: "Settings",
            bundle: .module
        )

        // MARK: - Section Headers

        public static let sectionProfile = String(
            localized: "settings.section_profile",
            defaultValue: "Profile",
            bundle: .module
        )

        public static let userName = String(
            localized: "settings.user_name",
            defaultValue: "Your Name",
            bundle: .module
        )

        public static let sectionManage = String(
            localized: "settings.section_manage",
            defaultValue: "Manage",
            bundle: .module
        )

        public static let accounts = String(
            localized: "settings.manage.accounts",
            defaultValue: "Accounts",
            bundle: .module
        )

        public static let categories = String(
            localized: "settings.manage.categories",
            defaultValue: "Categories",
            bundle: .module
        )

        public static let currencies = String(
            localized: "settings.manage.currencies",
            defaultValue: "Currencies",
            bundle: .module
        )

        public static let tags = String(
            localized: "settings.manage.tags",
            defaultValue: "Tags",
            bundle: .module
        )

        /// Manage › Recurring: the recurring transaction rules.
        public static let recurring = String(
            localized: "settings.manage.recurring",
            defaultValue: "Recurring",
            bundle: .module
        )

        /// The header card's version line; `%@` is the version and build, e.g. "1.4 (212)".
        public static let versionFormat = String(
            localized: "settings.header.version",
            defaultValue: "Version %@",
            bundle: .module
        )

        /// Settings › About: opens the donation sheet.
        public static let supportApp = String(
            localized: "settings.support_app",
            defaultValue: "Support {appName}",
            bundle: .module
        ).resolvingAppName()

        public static let sectionAbout = String(
            localized: "settings.section_about",
            defaultValue: "About",
            bundle: .module
        )

        /// Row that opens the Shared access screen (formerly "Sync").
        public static let sharedAccess = String(
            localized: "settings.shared_access",
            defaultValue: "Shared access",
            bundle: .module
        )

        /// The app syncs to a linked file (a shared space).
        public static let sharedAccessEnabled = String(
            localized: "settings.shared_access.enabled",
            defaultValue: "Enabled",
            bundle: .module
        )

        /// The app uses its own storage on this iPhone.
        public static let sharedAccessDisabled = String(
            localized: "settings.shared_access.disabled",
            defaultValue: "Disabled",
            bundle: .module
        )


        public static let defaultDataAddedToast = String(
            localized: "settings.toast.default_data_added",
            defaultValue: "Default categories added",
            bundle: .module
        )

        public static let voiceInputLanguage = String(
            localized: "settings.voice_input_language",
            defaultValue: "Voice input language",
            bundle: .module
        )

        public static let rateApp = String(
            localized: "settings.rate_app",
            defaultValue: "Rate app",
            bundle: .module
        )


        public static let addDefaultDataFailedTitle = String(
            localized: "settings.add_default_data_failed.title",
            defaultValue: "Couldn’t add default categories",
            bundle: .module
        )

        /// Message of the failure alerts for in-place actions.
        public static let actionFailedMessage = String(
            localized: "settings.action_failed.message",
            defaultValue: "Please try again.",
            bundle: .module
        )

        public static let sectionGeneral = String(
            localized: "settings.section_general",
            defaultValue: "General",
            bundle: .module
        )

        // MARK: - Privacy (App lock)

        public static let sectionPrivacy = String(
            localized: "settings.section_privacy",
            defaultValue: "Privacy",
            bundle: .module
        )

        public static let appLock = String(
            localized: "settings.app_lock",
            defaultValue: "App lock",
            bundle: .module
        )

        public static let appLockRequire = String(
            localized: "settings.app_lock_require",
            defaultValue: "Require",
            bundle: .module
        )

        public static let appLockDelayImmediately = String(
            localized: "settings.app_lock_delay_immediately",
            defaultValue: "Immediately",
            bundle: .module
        )

        public static let appLockDelayOneMinute = String(
            localized: "settings.app_lock_delay_one_minute",
            defaultValue: "After 1 minute",
            bundle: .module
        )

        public static let appLockDelayFiveMinutes = String(
            localized: "settings.app_lock_delay_five_minutes",
            defaultValue: "After 5 minutes",
            bundle: .module
        )

        /// %@: "Face ID", "Touch ID" or "Optic ID".
        public static let appLockFootnoteFormat = String(
            localized: "settings.app_lock_footnote_format",
            defaultValue: "Asks for %@ or your passcode to open {appName}. Siri can still add drafts while it’s locked.",
            bundle: .module
        ).resolvingAppName()

        public static let appLockFootnoteFingerprint = String(
            localized: "settings.app_lock_footnote_fingerprint",
            defaultValue: "Asks for your fingerprint or your screen lock to open {appName}.",
            bundle: .module
        ).resolvingAppName()

        public static let appLockFootnoteFace = String(
            localized: "settings.app_lock_footnote_face",
            defaultValue: "Asks for your face or your screen lock to open {appName}.",
            bundle: .module
        ).resolvingAppName()

        public static let appLockFootnoteBiometrics = String(
            localized: "settings.app_lock_footnote_biometrics",
            defaultValue: "Asks for biometrics or your screen lock to open {appName}.",
            bundle: .module
        ).resolvingAppName()

        public static let appLockFootnotePasscode: String = {
            #if os(Android)
            String(
                localized: "settings.app_lock_footnote_passcode.android",
                defaultValue: "Asks for your screen lock to open {appName}.",
                bundle: .module
            ).resolvingAppName()
            #else
            String(
                localized: "settings.app_lock_footnote_passcode",
                defaultValue: "Asks for your passcode to open {appName}. Siri can still add drafts while it’s locked.",
                bundle: .module
            ).resolvingAppName()
            #endif
        }()

        public static let appLockUnavailable: String = {
            #if os(Android)
            String(
                localized: "settings.app_lock_unavailable.android",
                defaultValue: "To use App lock, set a screen lock in your device’s settings.",
                bundle: .module
            )
            #else
            String(
                localized: "settings.app_lock_unavailable",
                defaultValue: "To use App lock, set a passcode in the iOS Settings app.",
                bundle: .module
            )
            #endif
        }()

        public static let appLockDelayFootnote = String(
            localized: "settings.app_lock_delay_footnote",
            defaultValue: "How long {appName} can stay in the background before it asks to unlock again.",
            bundle: .module
        ).resolvingAppName()

        public static let appLockTurnOnReason = String(
            localized: "settings.app_lock_turn_on_reason",
            defaultValue: "Turn on App lock",
            bundle: .module
        )

        public static let appLockTurnOffReason = String(
            localized: "settings.app_lock_turn_off_reason",
            defaultValue: "Turn off App lock",
            bundle: .module
        )

        public static let sectionTransactions = String(
            localized: "settings.section_transactions",
            defaultValue: "Transactions",
            bundle: .module
        )

        public static let sectionDataSharing = String(
            localized: "settings.section_data_sharing",
            defaultValue: "Data sharing",
            bundle: .module
        )

        // MARK: -

        public static let defaultCurrency = String(
            localized: "settings.default_currency",
            defaultValue: "Default currency",
            bundle: .module
        )

        public static let appLanguage = String(
            localized: "settings.app_language",
            defaultValue: "App language",
            bundle: .module
        )

        // MARK: - UI Language

        public static let uiLanguage = String(
            localized: "settings.ui_language",
            defaultValue: "Language",
            bundle: .module
        )

        public static let uiLanguageSystemDefault = String(
            localized: "settings.ui_language_system_default",
            defaultValue: "System",
            bundle: .module
        )

        public static let uiLanguagePickerTitle = String(
            localized: "settings.ui_language_picker_title",
            defaultValue: "Language",
            bundle: .module
        )

        public static let uiLanguageRestartTitle = String(
            localized: "settings.ui_language_restart_title",
            defaultValue: "Restart Required",
            bundle: .module
        )

        public static let uiLanguageRestartMessage = String(
            localized: "settings.ui_language_restart_message",
            defaultValue: "Please restart the app to apply the new language.",
            bundle: .module
        )

        // MARK: - Theme

        public static let theme = String(
            localized: "settings.theme",
            defaultValue: "Appearance",
            bundle: .module
        )

        public static let themeSystem = String(
            localized: "settings.theme_system",
            defaultValue: "System",
            bundle: .module
        )

        public static let themeLight = String(
            localized: "settings.theme_light",
            defaultValue: "Light",
            bundle: .module
        )

        public static let themeDark = String(
            localized: "settings.theme_dark",
            defaultValue: "Dark",
            bundle: .module
        )

        // MARK: - First Day of Week

        public static let firstWeekday = String(
            localized: "settings.first_weekday",
            defaultValue: "First day of week",
            bundle: .module
        )

        /// The picker option that follows the device's region (the region's day is its subtitle).
        public static let firstWeekdaySystem = String(
            localized: "settings.first_weekday_system",
            defaultValue: "System default",
            bundle: .module
        )

        /// The row's value while the setting follows the device's region.
        public static let firstWeekdaySystemValue = String(
            localized: "settings.first_weekday_system_value",
            defaultValue: "System",
            bundle: .module
        )

        // MARK: - Date Format

        public static let dateFormat = String(
            localized: "settings.date_format",
            defaultValue: "Date format",
            bundle: .module
        )

        public static let dateFormatSystemFull = String(
            localized: "settings.date_format_system_full",
            defaultValue: "System full",
            bundle: .module
        )

        public static let dateFormatSystemShort = String(
            localized: "settings.date_format_system_short",
            defaultValue: "System short",
            bundle: .module
        )

        public static let dateFormatMonthDayText = String(
            localized: "settings.date_format_month_day_text",
            defaultValue: "Month Day Year",
            bundle: .module
        )

        public static let dateFormatDayMonthNumeric = String(
            localized: "settings.date_format_day_month_numeric",
            defaultValue: "Day.Month.Year",
            bundle: .module
        )

        public static let dateFormatMonthDayNumeric = String(
            localized: "settings.date_format_month_day_numeric",
            defaultValue: "Month/Day/Year",
            bundle: .module
        )

        public static let dateFormatISO = String(
            localized: "settings.date_format_iso",
            defaultValue: "Year-Month-Day (ISO 8601)",
            bundle: .module
        )

        // MARK: - CSV Export / Import (menu item labels; screen strings are in Strings.Export)

        public static let exportTransactions = String(
            localized: "settings.export_transactions",
            defaultValue: "Export transactions",
            bundle: .module
        )

        public static let exportCSV = String(
            localized: "settings.export_csv",
            defaultValue: "Export CSV",
            bundle: .module
        )

        public static let importTransactions = String(
            localized: "settings.import_transactions",
            defaultValue: "Import transactions",
            bundle: .module
        )


        // MARK: - Default Data

        public static let addDefaultData = String(
            localized: "settings.add_default_data",
            defaultValue: "Add default categories",
            bundle: .module
        )

        /// Transactions › Apple Pay (iOS 27+). The product name, the same in every language.
        public static let applePay = String(
            localized: "settings.apple_pay",
            defaultValue: "Apple Pay",
            bundle: .module
        )

        public static let addDefaultDataAlertTitle = String(
            localized: "settings.add_default_data_alert_title",
            defaultValue: "Add default categories and accounts",
            bundle: .module
        )

        public static let addDefaultDataAlertMessage = String(
            localized: "settings.add_default_data_alert_message",
            defaultValue: "Do you want to create a default set of accounts and categories? Your existing data will not be affected",
            bundle: .module
        )

        // MARK: - Erase Data

        public static let eraseData = String(
            localized: "settings.erase_data",
            defaultValue: "Erase data",
            bundle: .module
        )

        public static let eraseDataMessage = String(
            localized: "settings.erase_data_message",
            defaultValue: "Are you sure you want to delete all stored data? Proceeding will delete all transactions, accounts, categories and favorites. This will also disable current data sync if enabled",
            bundle: .module
        )
    }
}
