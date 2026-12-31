import Assets
import Foundation

public extension Strings {
    /// Recurring transactions: the Repeat sheet over the transaction form, the shared
    /// `RepeatSettingsSection`, Settings › Manage › Recurring with New / Edit Recurring, and the
    /// reminders. Texts Transactions shows too are in `Strings.Common` (`repeat…`); the drafts row's
    /// are in `Strings.Transactions`.
    enum Recurring {
        // MARK: - Repeat sheet

        /// Repeat menu and End repeat menu: no repeat, no end.
        public static let never = String(
            localized: "recurring.never",
            defaultValue: "Never",
            bundle: .module
        )

        /// The "Every" row with the interval stepper.
        public static let every = String(
            localized: "recurring.every",
            defaultValue: "Every",
            bundle: .module
        )

        /// "1 day", "3 days": the value of the Every row.
        public static func days(_ count: Int) -> String {
            String(localized: "recurring.unit.days", defaultValue: "\(count) days", bundle: .module)
        }

        /// "1 week", "2 weeks".
        public static func weeks(_ count: Int) -> String {
            String(localized: "recurring.unit.weeks", defaultValue: "\(count) weeks", bundle: .module)
        }

        /// "1 month", "2 months".
        public static func months(_ count: Int) -> String {
            String(localized: "recurring.unit.months", defaultValue: "\(count) months", bundle: .module)
        }

        /// "1 year", "2 years".
        public static func years(_ count: Int) -> String {
            String(localized: "recurring.unit.years", defaultValue: "\(count) years", bundle: .module)
        }

        /// Start of the summary for an interval of 1.
        public static let everyDay = String(
            localized: "recurring.every.day",
            defaultValue: "Every day",
            bundle: .module
        )

        public static let everyWeek = String(
            localized: "recurring.every.week",
            defaultValue: "Every week",
            bundle: .module
        )

        public static let everyMonth = String(
            localized: "recurring.every.month",
            defaultValue: "Every month",
            bundle: .module
        )

        public static let everyYear = String(
            localized: "recurring.every.year",
            defaultValue: "Every year",
            bundle: .module
        )

        /// "Every day." / "Every 3 days.": the summary sentence of a daily schedule.
        public static func summaryDaily(cadence: String) -> String {
            String(
                format: String(localized: "recurring.summary.daily", defaultValue: "%@.", bundle: .module),
                cadence
            )
        }

        /// "Every week on Monday."
        public static func summaryWeekly(cadence: String, weekday: String) -> String {
            String(
                format: String(localized: "recurring.summary.weekly", defaultValue: "%1$@ on %2$@.", bundle: .module),
                cadence,
                weekday
            )
        }

        /// "Every month on the 16th." (`day` is the locale's ordinal: "16th", "16.").
        public static func summaryMonthly(cadence: String, day: String) -> String {
            String(
                format: String(localized: "recurring.summary.monthly", defaultValue: "%1$@ on the %2$@.", bundle: .module),
                cadence,
                day
            )
        }

        /// "Every year on 16 November."
        public static func summaryYearly(cadence: String, date: String) -> String {
            String(
                format: String(localized: "recurring.summary.yearly", defaultValue: "%1$@ on %2$@.", bundle: .module),
                cadence,
                date
            )
        }

        /// "Every month on the 16th. Next: 16 Dec.": a schedule sentence (`summaryDaily` …) followed by
        /// the next date, as one format so each language orders them its own way.
        public static func summaryWithNext(
            _ schedule: String,
            next date: String
        ) -> String {
            String(
                format: String(localized: "recurring.summary.withNext", defaultValue: "%1$@ Next: %2$@.", bundle: .module),
                schedule,
                date
            )
        }

        public static let endRepeat = String(
            localized: "recurring.endRepeat",
            defaultValue: "End repeat",
            bundle: .module
        )

        /// End repeat menu: ends on a chosen day.
        public static let onDate = String(
            localized: "recurring.endRepeat.onDate",
            defaultValue: "On date",
            bundle: .module
        )

        /// The date picker row under End repeat.
        public static let endDate = String(
            localized: "recurring.endDate",
            defaultValue: "End date",
            bundle: .module
        )

        public static let createAs = String(
            localized: "recurring.createAs",
            defaultValue: "Create as",
            bundle: .module
        )

        public static let createAsDraft = String(
            localized: "recurring.createAs.draft",
            defaultValue: "Draft",
            bundle: .module
        )

        public static let createAsTransaction = String(
            localized: "recurring.createAs.transaction",
            defaultValue: "Transaction",
            bundle: .module
        )

        /// Header above the Repeat sheet's Account, Amount and Tags switches (shown in uppercase).
        public static let keepSectionHeader = String(
            localized: "recurring.keep.header",
            defaultValue: "Keep from this transaction",
            bundle: .module
        )

        public static let remindMe = String(
            localized: "recurring.remindMe",
            defaultValue: "Remind me on the due day",
            bundle: .module
        )

        public static let reminderTime = String(
            localized: "recurring.reminderTime",
            defaultValue: "Reminder time",
            bundle: .module
        )

        /// Footnote under the Create as card for Draft: the rule stays on this device.
        public static let footnoteCreateAsDraft: String = {
            #if os(Android)
            String(
                localized: "recurring.footnote.createAsDraft.android",
                defaultValue: "Only on this device. Each draft waits in Transactions until you confirm it.",
                bundle: .module
            )
            #else
            String(
                localized: "recurring.footnote.createAsDraft",
                defaultValue: "Only on this iPhone. Each draft waits in Transactions until you confirm it.",
                bundle: .module
            )
            #endif
        }()

        /// Footnote under the Create as card for Transaction: the rule is shared with everyone in the space.
        public static let footnoteCreateAsTransaction = String(
            localized: "recurring.footnote.createAsTransaction",
            defaultValue: "Added on its own on the due day, for everyone in this space.",
            bundle: .module
        )

        /// Keep card footnote for Draft while Account is on.
        public static let footnoteKeepDraft = String(
            localized: "recurring.footnote.keepDraft",
            defaultValue: "Turned-off fields stay empty in each draft.",
            bundle: .module
        )

        /// Keep card footnote for Draft while Account is off (Amount is disabled then).
        public static let footnoteKeepDraftWithoutAccount = String(
            localized: "recurring.footnote.keepDraftWithoutAccount",
            defaultValue: "Turned-off fields stay empty in each draft. An amount needs an account for its currency.",
            bundle: .module
        )

        /// Keep card footnote for Transaction (only Tags shows).
        public static let footnoteKeepTransaction = String(
            localized: "recurring.footnote.keepTransaction",
            defaultValue: "Automatic transactions always keep the account and amount.",
            bundle: .module
        )

        /// Reminder card footnote (in red) while Remind me is on and notifications are off.
        public static let footnoteNotificationsOff: String = {
            #if os(Android)
            String(
                localized: "recurring.footnote.notificationsOff.android",
                defaultValue: "Notifications are off for {appName}. Turn them on in Settings › Notifications.",
                bundle: .module
            ).resolvingAppName()
            #else
            String(
                localized: "recurring.footnote.notificationsOff",
                defaultValue: "Notifications are off for {appName}. Turn them on in Settings › Notifications.",
                bundle: .module
            ).resolvingAppName()
            #endif
        }()

        /// Alert when Remind me is turned on while notifications are off in the system's settings.
        ///
        /// Android has texts of its own here: its settings have other names in some languages.
        public static let notificationsOffTitle: String = {
            #if os(Android)
            String(
                localized: "recurring.notificationsOff.title.android",
                defaultValue: "Notifications are off",
                bundle: .module
            )
            #else
            String(
                localized: "recurring.notificationsOff.title",
                defaultValue: "Notifications are off",
                bundle: .module
            )
            #endif
        }()

        public static let notificationsOffMessage: String = {
            #if os(Android)
            String(
                localized: "recurring.notificationsOff.message.android",
                defaultValue: "Turn on notifications for {appName} in Settings to get reminders.",
                bundle: .module
            ).resolvingAppName()
            #else
            String(
                localized: "recurring.notificationsOff.message",
                defaultValue: "Turn on notifications for {appName} in Settings to get reminders.",
                bundle: .module
            ).resolvingAppName()
            #endif
        }()

        /// Opens the app's notification settings.
        public static let notificationsOffOpenSettings: String = {
            #if os(Android)
            String(
                localized: "recurring.notificationsOff.openSettings.android",
                defaultValue: "Open Settings",
                bundle: .module
            )
            #else
            String(
                localized: "recurring.notificationsOff.openSettings",
                defaultValue: "Open Settings",
                bundle: .module
            )
            #endif
        }()

        /// Toast when deleting a rule failed (Recurring list, Edit Recurring).
        public static let deleteFailed = String(
            localized: "recurring.deleteFailed",
            defaultValue: "Couldn't delete the recurring transaction",
            bundle: .module
        )

        /// Toast on the Recurring list when Edit Recurring couldn't open the rule and closed.
        public static let openFailed = String(
            localized: "recurring.openFailed",
            defaultValue: "Couldn't open this recurring transaction",
            bundle: .module
        )

        // MARK: - Drafts in the Transactions list

        /// The name of Android's notification channel for reminders, shown in the system's settings.
        public static let reminderChannel = String(
            localized: "recurring.reminderChannel.android",
            defaultValue: "Recurring reminders",
            bundle: .module
        )

        // MARK: - Form labels and the reminder

        public static let formAmount = String(
            localized: "recurring.form.amount",
            defaultValue: "Amount",
            bundle: .module
        )

        /// A recurring reminder's text: "Rent is due today". No amount, by decision.
        public static func reminderDue(_ name: String) -> String {
            let format = String(
                localized: "recurring.reminder.due",
                defaultValue: "%@ is due today",
                bundle: .module
            )
            return String(format: format, name)
        }
    }
}

// MARK: - Settings › Manage › Recurring, New / Edit Recurring

public extension Strings.Recurring {
    // MARK: - List

    /// The list's title (Settings › Manage › Recurring).
    static let listTitle = String(
        localized: "recurring.list.title",
        defaultValue: "Recurring",
        bundle: .module
    )

    /// Header of the list section with rules past their end date.
    static let listEndedSection = String(
        localized: "recurring.list.ended",
        defaultValue: "Ended",
        bundle: .module
    )

    /// "Next 18 Nov": an active rule's next due day in its subtitle ("Monthly · Next 18 Nov").
    static func listNext(_ date: String) -> String {
        String(
            format: String(localized: "recurring.list.next", defaultValue: "Next %@", bundle: .module),
            date
        )
    }

    /// "Ended 31 Oct": an ended rule's end date in its subtitle ("Monthly · Ended 31 Oct").
    static func listEndedOn(_ date: String) -> String {
        String(
            format: String(localized: "recurring.list.endedOn", defaultValue: "Ended %@", bundle: .module),
            date
        )
    }

    /// The last part of an automatic rule's subtitle ("Weekly · Next 18 Nov · Automatic").
    static let listAutomatic = String(
        localized: "recurring.list.automatic",
        defaultValue: "Automatic",
        bundle: .module
    )

    /// Footnote under the list.
    static let listFootnote = String(
        localized: "recurring.list.footnote",
        defaultValue: "Swipe left to delete.",
        bundle: .module
    )

    static let emptyTitle = String(
        localized: "recurring.list.empty.title",
        defaultValue: "No recurring transactions",
        bundle: .module
    )

    static let emptyMessage = String(
        localized: "recurring.list.empty.message",
        defaultValue: "Turn on Repeat when you add a transaction, or tap + to set one up for later.",
        bundle: .module
    )

    /// "Delete “Rent”?": the delete confirmation's title (list swipe and Edit Recurring).
    static func deleteTitle(name: String) -> String {
        String(
            format: String(localized: "recurring.delete.title", defaultValue: "Delete “%@”?", bundle: .module),
            name
        )
    }

    static let deleteMessage = String(
        localized: "recurring.delete.message",
        defaultValue: "Transactions it already added stay. Its drafts waiting for review are removed.",
        bundle: .module
    )

    // MARK: - New / Edit Recurring

    /// New Recurring's title, also the list's + button.
    static let formNewTitle = String(
        localized: "recurring.form.newTitle",
        defaultValue: "New Recurring",
        bundle: .module
    )

    static let formEditTitle = String(
        localized: "recurring.form.editTitle",
        defaultValue: "Edit Recurring",
        bundle: .module
    )

    /// The Name row; its placeholder is the category's name once one is chosen.
    static let formName = String(
        localized: "recurring.form.name",
        defaultValue: "Name",
        bundle: .module
    )

    /// The Name field's placeholder before a category is chosen.
    static let formNamePlaceholder = String(
        localized: "recurring.form.namePlaceholder",
        defaultValue: "Optional",
        bundle: .module
    )

    /// The Starts row: the schedule's first day.
    static let formStarts = String(
        localized: "recurring.form.starts",
        defaultValue: "Starts",
        bundle: .module
    )

    /// The Account row's value for a draft rule without an account.
    static let formAnyAccount = String(
        localized: "recurring.form.anyAccount",
        defaultValue: "Any account",
        bundle: .module
    )

    /// Under the first card while there's no account: the Amount row is disabled.
    static let formAmountNeedsAccount = String(
        localized: "recurring.form.amountNeedsAccount",
        defaultValue: "Choose an account to enter an amount.",
        bundle: .module
    )

    /// VoiceOver label of ⓧ on the Account row (draft rules).
    static let formClearAccount = String(
        localized: "recurring.form.clearAccount",
        defaultValue: "Clear account",
        bundle: .module
    )

    /// The destructive row at the bottom of Edit Recurring.
    static let formDelete = String(
        localized: "recurring.form.delete",
        defaultValue: "Delete Recurring",
        bundle: .module
    )

    /// "Make “Rent” a draft?": confirmation before a shared (Transaction) rule becomes a draft rule on
    /// this device only.
    static func makeDraftTitle(name: String) -> String {
        String(
            format: String(localized: "recurring.makeDraft.title", defaultValue: "Make “%@” a draft?", bundle: .module),
            name
        )
    }

    static let makeDraftMessage: String = {
        #if os(Android)
        String(
            localized: "recurring.makeDraft.message.android",
            defaultValue: "Other people in this space will no longer see this rule. Its occurrences will wait for your review on this device.",
            bundle: .module
        )
        #else
        String(
            localized: "recurring.makeDraft.message",
            defaultValue: "Other people in this space will no longer see this rule. Its occurrences will wait for your review on this iPhone.",
            bundle: .module
        )
        #endif
    }()

    static let makeDraftConfirm = String(
        localized: "recurring.makeDraft.confirm",
        defaultValue: "Make Draft",
        bundle: .module
    )
}
