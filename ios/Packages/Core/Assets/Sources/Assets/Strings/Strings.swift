import Foundation

/// Base namespace for localized strings. Feature packages extend this enum
/// with their own nested enums and resolve keys from their own bundles.
/// Only strings shared across features live here (in `Common`).
public enum Strings {
    public enum Common {
        public static let cancel = String(
            localized: "common.cancel",
            defaultValue: "Cancel",
            bundle: .module
        )

        public static let save = String(
            localized: "common.save",
            defaultValue: "Save",
            bundle: .module
        )

        public static let delete = String(
            localized: "common.delete",
            defaultValue: "Delete",
            bundle: .module
        )

        public static let edit = String(
            localized: "common.edit",
            defaultValue: "Edit",
            bundle: .module
        )

        public static let done = String(
            localized: "common.done",
            defaultValue: "Done",
            bundle: .module
        )

        public static let ok = String(
            localized: "common.ok",
            defaultValue: "OK",
            bundle: .module
        )

        public static let confirm = String(
            localized: "common.confirm",
            defaultValue: "Confirm",
            bundle: .module
        )

        public static let close = String(
            localized: "common.close",
            defaultValue: "Close",
            bundle: .module
        )

        /// Accessibility label for the gear button that opens Settings on every tab.
        public static let settings = String(
            localized: "common.settings",
            defaultValue: "Settings",
            bundle: .module
        )

        public static let back = String(
            localized: "common.back",
            defaultValue: "Back",
            bundle: .module
        )

        public static let add = String(
            localized: "common.add",
            defaultValue: "Add",
            bundle: .module
        )

        public static let create = String(
            localized: "common.create",
            defaultValue: "Create",
            bundle: .module
        )

        public static let update = String(
            localized: "common.update",
            defaultValue: "Update",
            bundle: .module
        )

        // MARK: - Status
        public static let loading = String(
            localized: "common.loading",
            defaultValue: "Loading...",
            bundle: .module
        )

        public static let error = String(
            localized: "common.error",
            defaultValue: "Error",
            bundle: .module
        )

        public static let success = String(
            localized: "common.success",
            defaultValue: "Success",
            bundle: .module
        )

        public static let empty = String(
            localized: "common.empty",
            defaultValue: "No items",
            bundle: .module
        )

        // MARK: - Time Periods
        public static let today = String(
            localized: "period.today",
            defaultValue: "Today",
            bundle: .module
        )

        public static let yesterday = String(
            localized: "period.yesterday",
            defaultValue: "Yesterday",
            bundle: .module
        )

        public static let thisWeek = String(
            localized: "period.this_week",
            defaultValue: "This Week",
            bundle: .module
        )

        public static let thisMonth = String(
            localized: "period.this_month",
            defaultValue: "This Month",
            bundle: .module
        )

        public static let thisYear = String(
            localized: "period.this_year",
            defaultValue: "This Year",
            bundle: .module
        )

        public static let all = String(
            localized: "period.all",
            defaultValue: "All",
            bundle: .module
        )

        /// Period types in the period switcher menus (Transactions, Overview).
        public static let periodDay = String(
            localized: "period.day",
            defaultValue: "Day",
            bundle: .module
        )

        public static let periodWeek = String(
            localized: "period.week",
            defaultValue: "Week",
            bundle: .module
        )

        public static let periodMonth = String(
            localized: "period.month",
            defaultValue: "Month",
            bundle: .module
        )

        public static let periodYear = String(
            localized: "period.year",
            defaultValue: "Year",
            bundle: .module
        )

        public static let periodCustom = String(
            localized: "period.custom",
            defaultValue: "Custom",
            bundle: .module
        )

        public static let periodAllTime = String(
            localized: "period.allTime",
            defaultValue: "All time",
            bundle: .module
        )

        /// The custom period popover's start and end rows.
        public static let periodFrom = String(
            localized: "period.from",
            defaultValue: "From",
            bundle: .module
        )

        public static let periodTo = String(
            localized: "period.to",
            defaultValue: "To",
            bundle: .module
        )

        /// A range of days in the period switcher, e.g. "01.01.2022 – 06.11.2026".
        public static func periodRange(from: String, to: String) -> String {
            let format = String(
                localized: "period.range",
                defaultValue: "%1$@ – %2$@",
                bundle: .module
            )
            return String(format: format, from, to)
        }

        /// VoiceOver reading of a range of days, e.g. "from 03.01.2022 to 06.11.2026"; the days are in
        /// the Date format setting, as in the title.
        public static func periodRangeAccessibility(from: String, to: String) -> String {
            let format = String(
                localized: "period.range.accessibility",
                defaultValue: "from %1$@ to %2$@",
                bundle: .module
            )
            return String(format: format, from, to)
        }

        // MARK: - Shared across features

        // MARK: - Synced document

        public static let documentOpening = String(
            localized: "common.document.opening",
            defaultValue: "Opening your data…",
            bundle: .module
        )

        public static let documentDownloading = String(
            localized: "common.document.downloading",
            defaultValue: "Downloading from iCloud…",
            bundle: .module
        )

        public static let documentOpenFailedTitle = String(
            localized: "common.document.open_failed_title",
            defaultValue: "Can't Open Sync File",
            bundle: .module
        )

        public static let documentAccessDenied = String(
            localized: "common.document.access_denied",
            defaultValue: "The app can't access the shared file. Open Sharing settings and choose the file again.",
            bundle: .module
        )

        public static let documentDownloadFailed = String(
            localized: "common.document.download_failed",
            defaultValue: "iCloud couldn't download the file. Check your connection and try again.",
            bundle: .module
        )

        public static let documentUnreadable = String(
            localized: "common.document.unreadable",
            defaultValue: "The sync file can't be read. It may have been saved by a newer version of the app. The file wasn't changed.",
            bundle: .module
        )

        public static let documentReadFailed = String(
            localized: "common.document.read_failed",
            defaultValue: "The sync file couldn't be read right now. Try again in a moment.",
            bundle: .module
        )

        public static let documentMissing = String(
            localized: "common.document.missing",
            defaultValue: "The shared file can't be found. It may have been moved or deleted. Open Sharing settings and choose the file again.",
            bundle: .module
        )

        public static let tryAgain = String(
            localized: "accounts.try_again",
            defaultValue: "Try Again",
            bundle: .module
        )

        public static let total = String(
            localized: "transactions.total",
            defaultValue: "Total",
            bundle: .module
        )

        public static let formTags = String(
            localized: "transactions.form.tags",
            defaultValue: "Tags",
            bundle: .module
        )



        public static let voiceRecognitionLanguageDefault = String(
            localized: "settings.voice_recognition_language_default",
            defaultValue: "Default",
            bundle: .module
        )

        public static let voiceRecognitionLanguagePickerTitle = String(
            localized: "settings.voice_recognition_language_picker_title",
            defaultValue: "Recognition Language",
            bundle: .module
        )

        public static let voiceLanguageSectionWestern = String(
            localized: "settings.voice_language_section_western",
            defaultValue: "Western European",
            bundle: .module
        )

        public static let voiceLanguageSectionEastern = String(
            localized: "settings.voice_language_section_eastern",
            defaultValue: "Eastern European",
            bundle: .module
        )

        /// VoiceOver label of a ✕ that clears a field.
        public static let clear = String(
            localized: "common.clear",
            defaultValue: "Clear",
            bundle: .module
        )

        /// Shown instead of an amount for a favorite without a fixed amount.
        public static let anyAmount = String(
            localized: "common.any_amount",
            defaultValue: "Any amount",
            bundle: .module
        )

        /// Favorite row subtitle: "Category · Account".
        public static func subtitleDetails(category: String, account: String) -> String {
            let format = String(
                localized: "common.subtitle.details",
                defaultValue: "%1$@ · %2$@",
                bundle: .module
            )
            return String(format: format, category, account)
        }

        /// Transfer favorite row subtitle: "From → To".
        public static func subtitleTransfer(from: String, to: String) -> String {
            let format = String(
                localized: "common.subtitle.transfer",
                defaultValue: "%1$@ → %2$@",
                bundle: .module
            )
            return String(format: format, from, to)
        }

        public static func typeName(_ typeRawValue: String) -> String {
            switch typeRawValue {
            case "expense":
                return String(
                    localized: "transactions.type.expense",
                    defaultValue: "Expense",
                    bundle: .module
                )
            case "income":
                return String(
                    localized: "transactions.type.income",
                    defaultValue: "Income",
                    bundle: .module
                )
            case "transfer":
                return String(
                    localized: "transactions.type.transfer",
                    defaultValue: "Transfer",
                    bundle: .module
                )
            default:
                return String(
                    localized: "transactions.type.expense",
                    defaultValue: "Expense",
                    bundle: .module
                )
            }
        }

        // MARK: - Repeat (Recurring and the transaction form)

        /// The ↻ button's label, the Repeat sheet's title and its first row.
        public static let repeatTitle = String(
            localized: "common.repeat",
            defaultValue: "Repeat",
            bundle: .module
        )

        /// Toast after saving a transaction whose recurring rule couldn't be saved.
        public static let repeatSaveFailed = String(
            localized: "common.repeat.saveFailed",
            defaultValue: "Couldn't save the repeat",
            bundle: .module
        )

        /// Toast when the rule was saved but this device's reminder setting wasn't.
        public static let repeatReminderSaveFailed = String(
            localized: "common.repeat.reminderSaveFailed",
            defaultValue: "Couldn't save the reminder",
            bundle: .module
        )

        public static let repeatDaily = String(
            localized: "common.repeat.frequency.daily",
            defaultValue: "Daily",
            bundle: .module
        )

        public static let repeatWeekly = String(
            localized: "common.repeat.frequency.weekly",
            defaultValue: "Weekly",
            bundle: .module
        )

        public static let repeatMonthly = String(
            localized: "common.repeat.frequency.monthly",
            defaultValue: "Monthly",
            bundle: .module
        )

        public static let repeatYearly = String(
            localized: "common.repeat.frequency.yearly",
            defaultValue: "Yearly",
            bundle: .module
        )

        /// "Every 2 days" (2 or more): the header, the drafts row and the start of the summary.
        public static func repeatEveryDays(_ count: Int) -> String {
            String.localizedStringWithFormat(String(localized: "common.repeat.everyN.days", defaultValue: "Every %lld days", bundle: .module), count)
        }

        public static func repeatEveryWeeks(_ count: Int) -> String {
            String.localizedStringWithFormat(String(localized: "common.repeat.everyN.weeks", defaultValue: "Every %lld weeks", bundle: .module), count)
        }

        public static func repeatEveryMonths(_ count: Int) -> String {
            String.localizedStringWithFormat(String(localized: "common.repeat.everyN.months", defaultValue: "Every %lld months", bundle: .module), count)
        }

        public static func repeatEveryYears(_ count: Int) -> String {
            String.localizedStringWithFormat(String(localized: "common.repeat.everyN.years", defaultValue: "Every %lld years", bundle: .module), count)
        }

        public static let addAccount = String(
            localized: "common.add_account",
            defaultValue: "Add Account",
            bundle: .module
        )

        public static let editAccount = String(
            localized: "common.edit_account",
            defaultValue: "Edit Account",
            bundle: .module
        )

        public static let transactionsTitle = String(
            localized: "common.transactions_title",
            defaultValue: "Transactions",
            bundle: .module
        )

        public static let addCategory = String(
            localized: "common.add_category",
            defaultValue: "Add Category",
            bundle: .module
        )

        public static let editCategory = String(
            localized: "common.edit_category",
            defaultValue: "Edit Category",
            bundle: .module
        )

        public static let category = String(
            localized: "common.category",
            defaultValue: "Category",
            bundle: .module
        )

        public static let account = String(
            localized: "common.account",
            defaultValue: "Account",
            bundle: .module
        )

        public static let toAccount = String(
            localized: "common.to_account",
            defaultValue: "To Account",
            bundle: .module
        )

        /// Add / Edit Favorite, transfer: destination account placeholder.
        public static let favoriteToAccount = String(
            localized: "common.favorite_to_account",
            defaultValue: "To account",
            bundle: .module
        )

        public static let transactionOpenFailed = String(
            localized: "common.transaction_open_failed",
            defaultValue: "Couldn't open this transaction",
            bundle: .module
        )

        /// Last tile in the grid and last row in the list; also the empty state.
        public static let newFavorite = String(
            localized: "common.new_favorite",
            defaultValue: "New Favorite",
            bundle: .module
        )
    }
}
