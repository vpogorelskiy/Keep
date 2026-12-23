import AccountsApi
import Analytics
import Assets
import CategoriesApi
import Combine
import CombineCompat
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import Icons
import RecurringApi

public protocol RecurringRuleFormViewModelDeps {
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { get }
    var saveRecurringRuleUseCase: SaveRecurringRuleUseCase { get }
    var deleteRecurringRuleUseCase: DeleteRecurringRuleUseCase { get }
    var getRecurringReminderUseCase: GetRecurringReminderUseCase { get }
    var saveRecurringReminderUseCase: SaveRecurringReminderUseCase { get }
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var recurringOccurrences: any RecurringOccurrencesRunning { get }
    var recurringReminders: any RecurringRemindersScheduling { get }
    var analytics: any AnalyticsService { get }
    /// Tells the Recurring list underneath why the form closed without opening its rule.
    var feedback: RecurringRulesFeedback { get }
    /// The account a new rule starts with (the default, then the last used); nil or a missing
    /// account falls back to the first account.
    var preferredAccountId: String? { get }
}

/// New / Edit Recurring (Penpot "Recurring Transactions"): a one-screen table form, separate
/// from the transaction form. Expense | Income; Name, Amount, Account, Category, Tags; Starts and the
/// shared `RepeatSettingsSection` (Never isn't offered, no Keep switches); Delete Recurring when editing.
///
/// What a rule needs (`RecurringRule.validate()`): a category always. A draft rule may have Any
/// account (the Account row's clear button) and Any amount, but an amount needs an account (its
/// currency): without one the Amount row is disabled ("Any amount") with a footnote. A Transaction
/// rule needs its account and amount.
///
/// Saving goes through `SaveRecurringRuleUseCase` (edits change future occurrences only) and this
/// device's reminder setting, then runs the generator; it never adds a transaction itself. Create as
/// decides where the rule lives (`RecurringRuleScopePolicy`): switching an existing Transaction rule to
/// Draft moves it from the space to this iPhone, so it asks first ("Make … a draft?"); Draft to
/// Transaction moves it into the space without asking.
///
/// Failures: a failed save or delete shows a toast and keeps the form open; a rule saved without its
/// reminder setting keeps the form open too, and the next ✓ updates the same rule and retries the
/// reminder. A rule that can't be opened (gone, from a newer app, unreadable) closes the form with a
/// toast on the list (`RecurringRulesFeedback`).
@MainActor
public final class RecurringRuleFormViewModel: ObservableObject {
    public typealias Deps = RecurringRuleFormViewModelDeps

    // MARK: - Public Variables

    /// Expense or Income; rules have no transfers.
    @Published public private(set) var type: TransactionType = .expense
    /// The rule's name; empty uses the category's name in the list.
    @Published public var name = ""
    /// Nil is Any amount.
    @Published public private(set) var amount: Amount?
    @Published public private(set) var accountId: String?
    @Published public private(set) var categoryId: String?
    @Published public private(set) var tags: [String] = []
    /// The schedule and options cards; replaced once an edited rule has loaded.
    @Published public private(set) var repeatSettings: RepeatSettingsViewModel
    /// The keypad input while the amount sheet is open; nil when it is closed.
    @Published public private(set) var amountInput: String?
    @Published public private(set) var isLoading: Bool
    @Published public private(set) var isSaving = false
    /// The name in the "Make … a draft?" confirmation while it is up.
    ///
    /// ✓ would move a shared rule to this iPhone (Create as Transaction → Draft).
    @Published public var makeDraftConfirmation: String?
    @Published public var isConfirmingDelete = false
    /// The form is done (saved, deleted, or the rule is gone): the screen closes.
    @Published public private(set) var didFinish = false
    /// The failure toast to show (save, reminder or delete failed); the screen clears it.
    @Published public var failureMessage: String?

    public var isEditing: Bool { ruleId != nil }

    /// The chosen account, once the accounts have loaded.
    var account: Account? {
        accountId.flatMap { id in accounts.first { $0.id == id } }
    }

    public var title: String {
        isEditing ? Strings.Recurring.formEditTitle : Strings.Recurring.formNewTitle
    }

    public var analyticsScreen: AnalyticsScreen {
        isEditing ? .editRecurringRule : .addRecurringRule
    }

    /// The Name field's placeholder: the category's name, or "Optional" (the row's label already
    /// says Name).
    public var namePlaceholder: String {
        category?.name ?? Strings.Recurring.formNamePlaceholder
    }

    /// The Amount row's value: the amount, "Any amount" for a draft rule without one, else nothing.
    public var amountText: String? {
        if let amount { return format(amount) }
        return allowsAnyAmount ? Strings.Common.anyAmount : nil
    }

    public var categoryName: String? { category?.name }
    /// The Category row's catalogue icon: the category's own, else the default; nil until one is chosen.
    public var categoryIconId: String? { category.map { $0.icon ?? CatalogIconID.category } }
    public var tagsText: String? { tags.isEmpty ? nil : tags.joined(separator: Constants.tagSeparator) }

    /// The rule's name for alerts: its name, else its category's, else its type.
    public var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return category?.name ?? Strings.Common.typeName(type.rawValue)
    }

    /// ✓ is enabled: a category; for Create as Transaction also an account and an amount. A chosen
    /// account must exist (one deleted since is chosen again or cleared).
    public var isValid: Bool {
        guard !isLoading, !isSaving, category != nil else { return false }
        guard accountId == nil || account != nil else { return false }
        if allowsAnyAccount { return true }
        return account != nil && amount != nil
    }

    // MARK: - Constructors

    /// - Parameters:
    ///   - ruleId: the rule to edit; nil for New Recurring.
    ///   - now: today, for Starts and the summary (tests pass a fixed day).
    public init(
        deps: Deps,
        ruleId: String?,
        calendar: Calendar = .current,
        locale: Locale = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.deps = deps
        self.ruleId = ruleId
        self.calendar = calendar
        self.locale = locale
        self.now = now
        isLoading = ruleId != nil
        repeatSettings = RepeatSettingsViewModel(
            reminders: deps.recurringReminders,
            settings: nil,
            startDate: calendar.startOfDay(for: now()),
            allowsNever: false,
            showsKeepSection: false,
            startIsOccurrence: true,
            calendar: calendar,
            locale: locale,
            now: now
        )
        bindRepeatSettings()
    }

    // MARK: - Public Methods

    /// Loads the rule being edited and starts observing accounts and categories. Later calls do
    /// nothing once a load has completed; a cancelled load (the view's `.task` ended) leaves the form
    /// loading, so the next call loads again instead of showing a blank Edit form.
    public func start() async {
        guard !hasStarted else { return }
        if cancellables.isEmpty { observeAccountsAndCategories() }
        if let ruleId {
            guard await load(ruleId: ruleId) else { return }
            isLoading = false
        }
        hasStarted = true
    }

    /// Expense | Income. A category of the other type is cleared.
    public func setType(_ newValue: TransactionType) {
        guard newValue != .transfer, newValue != type else { return }
        type = newValue
        if let category, category.type != categoryType {
            categoryId = nil
        }
    }

    public func setTags(_ newValue: [String]) {
        tags = newValue
    }

    /// Opens the amount sheet; ignored without an account (the row is disabled then).
    public func openAmountSheet() {
        guard isAmountEnabled else {
            Logger.shared.info("[RecurringRuleForm] Amount sheet not opened: no account for its currency")
            return
        }
        amountInput = amount.map { $0.magnitude.plainString() } ?? ""
    }

    /// The Account row's ⓧ (draft rules): Any account, and so Any amount too.
    public func clearAccount() {
        guard allowsAnyAccount else { return }
        accountId = nil
        amount = nil
    }

    public func pressAmountKey(_ key: KeypadKey) {
        guard let amountInput else { return }
        self.amountInput = AmountInputBuffer.applying(key, to: amountInput)
    }

    /// Done on the amount sheet: an empty input is Any amount (draft rules only).
    public func confirmAmount() {
        guard let amountInput, canConfirmAmount(amountInput) else { return }
        amount = amountInput.isEmpty ? nil : parsedAmount(amountInput)
        self.amountInput = nil
    }

    public func closeAmountSheet() {
        amountInput = nil
    }

    /// ✓. Switching an existing Transaction rule to Draft moves it from the space to this iPhone, so
    /// it asks first (`makeDraftConfirmation`).
    public func save() async {
        guard isValid, let settings = repeatSettings.settings else {
            Logger.shared.info("[RecurringRuleForm] Save ignored: the form isn't complete")
            return
        }
        let scope = RecurringRuleScopePolicy.scope(addAutomatically: settings.addAutomatically)
        if let original, original.scope == .shared, scope == .private {
            makeDraftConfirmation = displayName
            return
        }
        await performSave(settings)
    }

    /// Make Draft in the confirmation: saves with the rule moved to this device.
    public func confirmMakeDraft() async {
        makeDraftConfirmation = nil
        guard let settings = repeatSettings.settings else {
            Logger.shared.info("[RecurringRuleForm] Make draft confirmed without repeat settings")
            return
        }
        await performSave(settings)
    }

    /// Delete Recurring: asks first.
    public func requestDelete() {
        isConfirmingDelete = true
    }

    /// Delete in the confirmation. A failure is logged, tracked and shown as a toast; the form stays
    /// open.
    public func confirmDelete() async {
        isConfirmingDelete = false
        guard let ruleId else {
            Logger.shared.info("[RecurringRuleForm] Delete confirmed on a new rule")
            return
        }
        do {
            try await deps.deleteRecurringRuleUseCase.execute(id: ruleId)
            didFinish = true
        } catch {
            Logger.shared.error("[RecurringRuleForm] Couldn't delete rule \(ruleId): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .recurringRule, operation: .delete)
            failureMessage = Strings.Recurring.deleteFailed
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let ruleId: String?
    private let calendar: Calendar
    private let locale: Locale
    private let now: () -> Date
    private var original: RecurringRule?
    private var originalReminder: RecurringReminder?
    private var accounts: [Account] = []
    private var categories: [SpendingCategory] = []
    /// A completed `start()`: the rule (if any) has loaded, or the form has closed.
    private var hasStarted = false
    /// New Recurring has filled in the preferred account (once the accounts loaded).
    private var hasPickedInitialAccount = false
    private var cancellables = Set<AnyCancellable>()
    private var repeatSettingsCancellable: AnyCancellable?

    private var category: SpendingCategory? {
        categoryId.flatMap { id in categories.first { $0.id == id } }
    }

    // MARK: - Constants

    private enum Constants {
        static let tagSeparator = ", "
    }
}

// MARK: - RecurringRuleFormContext

extension RecurringRuleFormViewModel: RecurringRuleFormContext {
    public var categoryType: CategoryType {
        type == .income ? .income : .expense
    }

    public func setAccount(accountId: String) {
        self.accountId = accountId
    }

    public func setCategory(categoryId: String) {
        self.categoryId = categoryId
    }
}

// MARK: - Private Methods

private extension RecurringRuleFormViewModel {
    /// The form reads Create as (Any amount, ✓), so changes in the cards redraw it.
    func bindRepeatSettings() {
        repeatSettingsCancellable = repeatSettings.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
    }

    func observeAccountsAndCategories() {
        // TODO(KEEP-134): read the stream with `for await`.
        AnyPublisher.following { [deps] in deps.observeAccountsUseCase.execute() }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] accounts in
                self?.accountsChanged(accounts)
            }
            .store(in: &cancellables)
        deps.observeCategoriesUseCase.execute()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] categories in
                self?.categories = categories
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    func accountsChanged(_ accounts: [Account]) {
        self.accounts = accounts
        // A new rule starts with the preferred account, once: an account cleared to Any account stays
        // cleared when the accounts change. An edited rule keeps its own.
        if !isEditing, !hasPickedInitialAccount, !accounts.isEmpty {
            hasPickedInitialAccount = true
            if accountId == nil {
                let preferred = deps.preferredAccountId.flatMap { id in accounts.first { $0.id == id } }
                accountId = (preferred ?? accounts.first)?.id
            }
        }
        objectWillChange.send()
    }

    /// Loads the edited rule and this device's reminder setting into the form. Returns false when
    /// cancelled: nothing is applied and the form stays loading (✓ disabled), so a save can't create a
    /// new rule from a blank form; `start()` loads again next time.
    func load(ruleId: String) async -> Bool {
        let rule: RecurringRule
        do {
            guard let found = try await deps.getRecurringRulesUseCase.execute(id: ruleId) else {
                // Deleted on another device while the list was open: nothing left to edit.
                Logger.shared.info("[RecurringRuleForm] Rule \(ruleId) is gone; closing the form")
                closeUnopened()
                return true
            }
            rule = found
        } catch is CancellationError {
            Logger.shared.info("[RecurringRuleForm] Loading rule \(ruleId) was cancelled; the next start loads it again")
            return false
        } catch {
            Logger.shared.error("[RecurringRuleForm] Couldn't load rule \(ruleId): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .recurringRule, operation: .read)
            closeUnopened()
            return true
        }
        guard rule.isSupported, let type = rule.type.transactionType else {
            // The list doesn't open rules from a newer app; this one changed while it was opening.
            Logger.shared.info("[RecurringRuleForm] Rule \(ruleId) is from a newer app; closing the form")
            closeUnopened()
            return true
        }
        guard case .loaded(let reminder) = await loadReminder(ruleId: ruleId) else { return false }
        apply(rule, type: type, reminder: reminder)
        return true
    }

    /// What reading this device's reminder setting gave.
    enum ReminderRead {
        /// The setting, or nil when there is none (or it couldn't be read: logged, shown as off).
        case loaded(RecurringReminder?)
        /// The read was cancelled: nothing is known, so nothing is applied.
        case cancelled
    }

    /// Reads the reminder setting of the device. A failed read shows Remind me off and is logged; saving then
    /// leaves the stored setting alone unless the user turns Remind me on. A cancelled read isn't a
    /// failure: it is logged at `.info` and the caller applies nothing.
    func loadReminder(ruleId: String) async -> ReminderRead {
        do {
            return .loaded(try await deps.getRecurringReminderUseCase.execute(ruleId: ruleId))
        } catch is CancellationError {
            Logger.shared.info("[RecurringRuleForm] Reading the reminder setting of rule \(ruleId) was cancelled")
            return .cancelled
        } catch {
            Logger.shared.error("[RecurringRuleForm] Couldn't read the reminder setting of rule \(ruleId): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .recurringRule, operation: .read)
            return .loaded(nil)
        }
    }

    func apply(
        _ rule: RecurringRule,
        type: TransactionType,
        reminder: RecurringReminder?
    ) {
        original = rule
        originalReminder = reminder
        self.type = type
        name = rule.description
        amount = rule.amount
        accountId = rule.accountId
        categoryId = rule.categoryId
        tags = rule.tags
        let settings = RepeatSettings(
            frequency: rule.frequency,
            interval: rule.interval,
            endDate: rule.endDate,
            addAutomatically: rule.addAutomatically,
            remindsOnDueDay: reminder?.isEnabled ?? false,
            reminderTimeOfDayMinutes: reminder?.timeOfDayMinutes ?? RecurringReminder.defaultTimeOfDayMinutes
        )
        repeatSettings = RepeatSettingsViewModel(
            reminders: deps.recurringReminders,
            settings: settings,
            startDate: rule.startDate.startDate(in: calendar),
            allowsNever: false,
            showsKeepSection: false,
            startIsOccurrence: true,
            calendar: calendar,
            locale: locale,
            now: now
        )
        bindRepeatSettings()
    }

    func performSave(_ settings: RepeatSettings) async {
        guard let rule = makeRule(settings) else {
            Logger.shared.info("[RecurringRuleForm] Save ignored: no category or no rule type")
            return
        }
        isSaving = true
        defer { isSaving = false }
        let saved: RecurringRule
        do {
            saved = try await deps.saveRecurringRuleUseCase.execute(rule: rule)
        } catch {
            Logger.shared.error("[RecurringRuleForm] Couldn't save rule \(rule.id): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .recurringRule, operation: .save)
            failureMessage = Strings.Common.repeatSaveFailed
            return
        }
        let isReminderSaved = await saveReminder(of: saved, settings: settings)
        // The rule may already be due (a start today or earlier); the generator makes it now.
        let runner = deps.recurringOccurrences
        Task { await runner.runNow() }
        guard isReminderSaved else {
            // The rule is saved: the form now edits it, so the next ✓ updates this rule (not a new
            // one) and retries the reminder.
            original = saved
            failureMessage = Strings.Common.repeatReminderSaveFailed
            return
        }
        didFinish = true
    }

    /// The rule ✓ saves: the form's fields over the original (edits keep its id, creator, skipped
    /// days and dates). Nil without a category or for a type rules don't have.
    func makeRule(_ settings: RepeatSettings) -> RecurringRule? {
        guard let categoryId, let ruleType = RecurringRuleType(transactionType: type) else { return nil }
        let timestamp = now()
        return RecurringRule(
            id: original?.id ?? UUID().uuidString,
            scope: RecurringRuleScopePolicy.scope(addAutomatically: settings.addAutomatically),
            type: ruleType,
            amount: amount,
            accountId: accountId,
            categoryId: categoryId,
            description: name.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: tags,
            createdBy: original?.createdBy,
            frequency: settings.frequency,
            interval: settings.interval,
            startDate: CalendarDay(repeatSettings.startDate, in: calendar),
            endDate: settings.endDate,
            generateFrom: original?.generateFrom,
            addAutomatically: settings.addAutomatically,
            skippedDates: original?.skippedDates ?? [],
            createdAt: original?.createdAt ?? timestamp,
            updatedAt: timestamp
        )
    }

    /// Saves Remind me and Reminder time when they are on, or were stored before. Returns false when
    /// the save failed (logged and tracked); the rule is saved either way.
    func saveReminder(
        of rule: RecurringRule,
        settings: RepeatSettings
    ) async -> Bool {
        guard settings.remindsOnDueDay || originalReminder != nil else { return true }
        let reminder = RecurringReminder(
            ruleId: rule.id,
            isEnabled: settings.remindsOnDueDay,
            timeOfDayMinutes: settings.reminderTimeOfDayMinutes
        )
        guard reminder != originalReminder else { return true }
        do {
            try await deps.saveRecurringReminderUseCase.execute(reminder: reminder)
            originalReminder = reminder
            return true
        } catch {
            Logger.shared.error("[RecurringRuleForm] Rule \(rule.id) saved, but its reminder setting wasn't: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .recurringRule, operation: .save)
            return false
        }
    }

    /// Edit Recurring couldn't open its rule: the form closes and the list says so.
    func closeUnopened() {
        deps.feedback.post(Strings.Recurring.openFailed)
        didFinish = true
    }

    func format(_ amount: Amount) -> String {
        guard let account else { return amount.magnitude.plainString() }
        return CurrencyFormatter.format(amount: amount.magnitude.decimal, currencyCode: account.currencyCode, locale: locale)
    }
}
