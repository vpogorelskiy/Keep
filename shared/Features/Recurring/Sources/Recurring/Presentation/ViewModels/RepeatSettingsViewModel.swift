#if canImport(SkipFuse)
import SkipFuse
#endif
import Assets
import CoreDomain
import CoreUtilities
import Foundation
import Observation
import RecurringApi

/// The working copy behind `RepeatSettingsSection`.
///
/// The schedule card (Repeat, Every, End repeat and the summary), the Create as card with its footnote, the
/// "Keep from this transaction" switches (Account, Amount, Tags; the Repeat sheet only) with their footnote,
/// and the reminder card (Remind me, Reminder time) with the notifications-off warning. The Repeat sheet of
/// the transaction form and the rule form both use it; nothing is applied until the owner reads `settings`
/// (✓), so ✕ simply drops the copy.
///
/// Create as also decides who has the rule (`RecurringRuleScopePolicy`): Draft keeps it on this
/// iPhone, Transaction shares it with everyone in the space and always keeps the transaction's
/// account and amount, so only the Tags switch shows. An amount needs an account (its currency): while
/// Account is off, Amount shows off and disabled, and turning Account back on restores Amount's
/// previous position. Hidden switches keep their positions for a switch back to Draft.
@MainActor
@Observable
public final class RepeatSettingsViewModel: Identifiable {
    /// The Repeat menu's options; `never` only where Repeat can be turned off (the transaction form).
    public enum Frequency: Hashable, Identifiable {
        case never
        case repeats(RecurrenceFrequency)

        public var id: String {
            switch self {
            case .never: Constants.neverId
            case .repeats(let frequency): frequency.storedValue
            }
        }
    }

    /// Create as.
    public enum CreateAs: Hashable, CaseIterable, Identifiable {
        /// A draft waits in Transactions for the user to confirm it; the rule stays on this device.
        case draft
        /// A normal transaction is added on the due day; the rule is shared, with a fixed amount.
        case transaction

        public var id: Self { self }
    }

    // MARK: - Public Variables

    public let id = UUID()
    /// Shows the "Keep from this transaction" switches (the Repeat sheet); the rule form edits the
    /// values directly instead.
    public let showsKeepSection: Bool

    public private(set) var frequency: Frequency
    /// Every N units of `frequency`; within `intervalRange`.
    public private(set) var interval: Int
    /// The Every stepper's range.
    ///
    /// 1...99, or up to a larger interval the edited rule already has (at most
    /// `RecurrenceSchedule.maximumInterval`), so loading such a rule doesn't change it.
    public let intervalRange: ClosedRange<Int>
    /// The last day an occurrence may fall on; nil repeats forever ("End repeat: Never").
    public private(set) var endDate: Date?
    public private(set) var createAs: CreateAs
    /// Keep: Account (Draft only; Create as Transaction always keeps it).
    public private(set) var keepsAccount: Bool
    /// Keep: Tags.
    public private(set) var keepsTags: Bool
    public private(set) var remindsOnDueDay: Bool
    /// Today at the reminder's time of day (only the hour and minute count).
    public private(set) var reminderTime: Date
    /// Notification permission; nil until read. `.denied` turns the options footnote red.
    public private(set) var permission: RecurringReminderPermission?
    /// The "Notifications are off" alert (Cancel / Open Settings): Remind me was turned on while
    /// notifications are off for the app. The switch stays on either way.
    public var isNotificationsOffAlertPresented = false
    /// The start of the schedule: the transaction's date, or the rule's Starts row.
    public private(set) var startDate: Date

    /// The Repeat menu's options in order.
    public var frequencyOptions: [Frequency] {
        (allowsNever ? [.never] : []) + RecurrenceFrequency.supported.map(Frequency.repeats)
    }

    public var isRepeating: Bool {
        if case .repeats = frequency { return true }
        return false
    }

    /// Keep: Amount as shown: off while Account is off (an amount needs an account).
    public var keepsAmount: Bool {
        keepsAccount && keepsAmountChoice
    }

    /// The Account and Amount switches show for Create as Draft only: an automatic transaction always
    /// keeps both.
    public var showsKeepAccountAndAmount: Bool {
        createAs == .draft
    }

    /// Amount can be switched only while Account is on.
    public var isKeepAmountEnabled: Bool {
        keepsAccount
    }

    /// Under the Keep switches: what a switched-off field does, or that automatic transactions keep
    /// the account and amount.
    public var keepFootnote: String {
        switch createAs {
        case .draft: keepsAccount ? Strings.Recurring.footnoteKeepDraft : Strings.Recurring.footnoteKeepDraftWithoutAccount
        case .transaction: Strings.Recurring.footnoteKeepTransaction
        }
    }

    /// Under the Create as card: where the rule lives and what each occurrence becomes.
    public var createAsFootnote: String {
        switch createAs {
        case .draft: Strings.Recurring.footnoteCreateAsDraft
        case .transaction: Strings.Recurring.footnoteCreateAsTransaction
        }
    }

    /// The reminder card (Remind me, Reminder time).
    var showsReminder: Bool {
        reminders != nil
    }

    /// Notifications are off while Remind me is on: the reminder card gets the red warning.
    public var isOptionsFootnoteWarning: Bool {
        remindsOnDueDay && permission == .denied
    }

    /// Under the reminder card, in red: notifications are off while Remind me is on. Nil otherwise.
    public var optionsFootnote: String? {
        isOptionsFootnoteWarning ? Strings.Recurring.footnoteNotificationsOff : nil
    }

    /// "1 month": the Every row's value; nil while Repeat is Never.
    public var intervalText: String? {
        guard case .repeats(let frequency) = frequency else { return nil }
        return RepeatFormatting.intervalText(frequency, interval: interval)
    }

    /// "Every month on the 16th. Next: 16 Dec."; nil while Repeat is Never.
    public var summary: String? {
        guard let schedule else { return nil }
        let start = CalendarDay(startDate, in: calendar)
        let today = CalendarDay(now(), in: calendar)
        // On the transaction form the start is the transaction being saved, so the next one is what
        // generation makes; a rule from the Recurring form makes its start day too.
        let first = startIsOccurrence ? start : start.adding(days: 1)
        let next = schedule.nextOccurrence(onOrAfter: max(first, today))
        return RepeatFormatting.summary(schedule: schedule, next: next, today: today, calendar: calendar, locale: locale)
    }

    /// What ✓ applies: nil for Never.
    public var settings: RepeatSettings? {
        guard case .repeats(let frequency) = frequency else { return nil }
        let addAutomatically = createAs == .transaction
        return RepeatSettings(
            frequency: frequency,
            interval: interval,
            endDate: endDate.map { CalendarDay($0, in: calendar) },
            addAutomatically: addAutomatically,
            keepsAccount: keepsAccount,
            // The switch's own position: it only counts while Account is on (the use case checks).
            keepsAmount: keepsAmountChoice,
            keepsTags: keepsTags,
            remindsOnDueDay: remindsOnDueDay,
            reminderTimeOfDayMinutes: reminderTimeOfDayMinutes
        )
    }

    /// The earliest end date: the schedule can't end before it starts.
    public var earliestEndDate: Date {
        calendar.startOfDay(for: startDate)
    }

    // MARK: - Constructors

    /// - Parameters:
    ///   - reminders: the notification permission behind Remind me; `nil` hides it.
    ///   - settings: the settings to edit; nil starts with `defaultFrequency` (Repeat was off).
    ///   - startDate: the schedule's first day.
    ///   - allowsNever: offers Never in the Repeat menu (the transaction form; a rule always repeats).
    ///   - showsKeepSection: shows the Keep from this transaction switches (the transaction form).
    ///   - startIsOccurrence: the start day is an occurrence still to make (the Recurring form), not
    ///     the transaction being saved; the summary's "Next" can then be the start itself.
    ///   - now: today, for the summary's next date (tests pass a fixed day).
    public init(
        reminders: (any RecurringRemindersScheduling)?,
        settings: RepeatSettings?,
        startDate: Date,
        allowsNever: Bool = true,
        showsKeepSection: Bool = true,
        startIsOccurrence: Bool = false,
        calendar: Calendar = .app,
        locale: Locale = .app,
        now: @escaping () -> Date = Date.init
    ) {
        self.reminders = reminders
        self.allowsNever = allowsNever
        self.showsKeepSection = showsKeepSection
        self.startIsOccurrence = startIsOccurrence
        self.calendar = calendar
        self.locale = locale
        self.now = now
        self.startDate = startDate
        let initial = settings ?? RepeatSettings(frequency: Constants.defaultFrequency)
        frequency = .repeats(initial.frequency)
        let range = Constants.intervalRange.lowerBound...max(
            Constants.intervalRange.upperBound,
            min(initial.interval, RecurrenceSchedule.maximumInterval)
        )
        intervalRange = range
        interval = min(max(initial.interval, range.lowerBound), range.upperBound)
        endDate = initial.endDate.map { $0.startDate(in: calendar) }
        createAs = initial.addAutomatically ? .transaction : .draft
        keepsAccount = initial.keepsAccount
        keepsAmountChoice = initial.keepsAmount
        keepsTags = initial.keepsTags
        remindsOnDueDay = initial.remindsOnDueDay
        reminderTime = Self.time(ofDayMinutes: initial.reminderTimeOfDayMinutes, calendar: calendar, now: now())
    }

    // MARK: - Public Methods

    /// Keeps the notification permission for the footnote up to date, until the calling task is cancelled.
    ///
    /// Notifications may be turned on in Settings while the sheet is open. The scheduler reads the permission again
    /// on return, whatever the views do meanwhile: behind Android's app lock they stand still (ADR 0090).
    public func observePermission() async {
        guard let reminders else { return }
        let updates = reminders.permissionUpdates()
        permission = await reminders.permission()
        for await newValue in updates {
            permission = newValue
        }
    }

    public func setFrequency(_ newValue: Frequency) {
        guard newValue != .never || allowsNever else { return }
        frequency = newValue
    }

    /// Every N; kept within `intervalRange`.
    public func setInterval(_ newValue: Int) {
        interval = min(max(newValue, intervalRange.lowerBound), intervalRange.upperBound)
    }

    /// End repeat: On date starts a year after the start; Never clears the date.
    public func setEndsOnDate(_ endsOnDate: Bool) {
        guard endsOnDate else {
            endDate = nil
            return
        }
        guard endDate == nil else { return }
        endDate = calendar.date(byAdding: .year, value: 1, to: earliestEndDate) ?? earliestEndDate
    }

    public func setEndDate(_ newValue: Date) {
        endDate = max(newValue, earliestEndDate)
    }

    /// Create as; it also moves the rule between this iPhone (Draft) and the space (Transaction).
    public func setCreateAs(_ newValue: CreateAs) {
        createAs = newValue
    }

    /// Keep: Account. Off also shows Amount off; on again restores Amount's previous position.
    public func setKeepsAccount(_ newValue: Bool) {
        keepsAccount = newValue
    }

    /// Keep: Amount. Ignored while Account is off (the switch is disabled then).
    public func setKeepsAmount(_ newValue: Bool) {
        guard isKeepAmountEnabled else { return }
        keepsAmountChoice = newValue
    }

    public func setKeepsTags(_ newValue: Bool) {
        keepsTags = newValue
    }

    /// Remind me. Turning it on while notifications are already off shows the "Notifications are off"
    /// alert (iOS won't ask again); otherwise the first turn-on asks for notifications (the system
    /// prompt, once). Either way the switch stays on, and a refusal shows the red footnote.
    public func setRemindsOnDueDay(_ newValue: Bool) async {
        remindsOnDueDay = newValue
        guard newValue, let reminders else { return }
        let current = await reminders.permission()
        permission = current
        if current == .denied {
            // The switch may have been turned off again while the permission was read.
            isNotificationsOffAlertPresented = remindsOnDueDay
            return
        }
        guard !hasRequestedPermission else { return }
        hasRequestedPermission = true
        permission = await reminders.requestPermission()
    }

    public func setReminderTime(_ newValue: Date) {
        reminderTime = newValue
    }

    /// The rule form's Starts row.
    public func setStartDate(_ newValue: Date) {
        startDate = newValue
        if let endDate, endDate < earliestEndDate {
            self.endDate = earliestEndDate
        }
    }

    // MARK: - Private Variables

    /// The Amount switch's own position, kept while Account is off.
    private var keepsAmountChoice: Bool
    @ObservationIgnored private var hasRequestedPermission = false
    private let allowsNever: Bool
    private let startIsOccurrence: Bool
    private let reminders: (any RecurringRemindersScheduling)?
    private let calendar: Calendar
    private let locale: Locale
    private let now: () -> Date

    private var schedule: RecurrenceSchedule? {
        guard case .repeats(let frequency) = frequency else { return nil }
        return RecurrenceSchedule(
            frequency: frequency,
            interval: interval,
            startDate: CalendarDay(startDate, in: calendar),
            endDate: endDate.map { CalendarDay($0, in: calendar) }
        )
    }

    private var reminderTimeOfDayMinutes: Int {
        let components = calendar.dateComponents([.hour, .minute], from: reminderTime)
        return (components.hour ?? 0) * Constants.minutesPerHour + (components.minute ?? 0)
    }

    // MARK: - Constants

    private enum Constants {
        static let neverId = "never"
        /// Most repeats are monthly (rent, subscriptions, salary), so Repeat starts there.
        static let defaultFrequency = RecurrenceFrequency.monthly
        /// The Every stepper's usual range; a loaded rule may extend it (`intervalRange`).
        static let intervalRange = 1...99
        static let minutesPerHour = 60
    }
}

// MARK: - Private Methods

private extension RepeatSettingsViewModel {
    static func time(
        ofDayMinutes minutes: Int,
        calendar: Calendar,
        now: Date
    ) -> Date {
        let midnight = calendar.startOfDay(for: now)
        return calendar.date(
            bySettingHour: minutes / Constants.minutesPerHour,
            minute: minutes % Constants.minutesPerHour,
            second: 0,
            of: midnight
        ) ?? midnight
    }
}
