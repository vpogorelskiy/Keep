import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CombineCompat
import CoreDomain
import CoreUI
import CoreUtilities
import Foundation
import Observation
import RecurringApi

public protocol RecurringRulesViewModelDeps {
    var observeRecurringRulesUseCase: ObserveRecurringRulesUseCase { get }
    var deleteRecurringRuleUseCase: DeleteRecurringRuleUseCase { get }
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var analytics: any AnalyticsService { get }
    /// Messages from Edit Recurring, which closes as it sends them.
    var feedback: RecurringRulesFeedback { get }
}

/// Settings › Manage › Recurring: the rules, kept up to date as they change (also from
/// other devices). Active rules by next date come first (rules from a newer app among them, without a
/// next date and not editable), then ended rules. A trailing swipe deletes after a confirmation.
/// Failures show as a toast: a failed delete, and Edit Recurring that couldn't open its rule
/// (`RecurringRulesFeedback`).
@MainActor
@Observable
public final class RecurringRulesViewModel {
    public typealias Deps = RecurringRulesViewModelDeps

    /// One rule as the list shows it.
    public struct Row: Identifiable, Equatable {
        public let id: String
        /// The category's catalogue icon, or the type's symbol without a category.
        public let iconId: String
        /// The rule's name, else its category's name, else its type.
        public let title: String
        /// "Monthly · Next 18 Nov · Automatic", "Monthly · Ended 31 Oct"; nil when there's nothing to say.
        public let subtitle: String?
        /// The fixed amount without a sign; nil for Any amount, or when it is hidden.
        public let amountText: String?
        /// The rule has a fixed amount, but its account is gone, so there is no currency to show it in.
        ///
        /// The amount column stays empty (like a draft whose account isn't known).
        public let isAmountHidden: Bool
        public let kind: MoneyKind
        /// False for a rule from a newer app: listed, but it can't be opened.
        public let isEditable: Bool
        public let isEnded: Bool
    }

    // MARK: - Public Variables

    public private(set) var activeRows: [Row] = []
    public private(set) var endedRows: [Row] = []
    /// False until the rules were read once.
    public private(set) var hasLoaded = false
    /// The rule whose delete confirmation is up.
    public var pendingDeletion: Row?
    /// The failure toast to show; the toast clears it.
    public var toast: Toast?

    public var isEmpty: Bool {
        hasLoaded && activeRows.isEmpty && endedRows.isEmpty
    }

    // MARK: - Constructors

    /// - Parameter now: today, for the next and end dates' year (tests pass a fixed day).
    public init(
        deps: Deps,
        calendar: Calendar = .current,
        locale: Locale = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.deps = deps
        self.calendar = calendar
        self.locale = locale
        self.now = now
    }

    // MARK: - Public Methods

    /// Follows the rules, accounts and categories, and messages from Edit Recurring, until the calling task
    /// is cancelled.
    ///
    /// The screen calls it from `.task`, so it runs again when Edit Recurring closes.
    public func observe() async {
        async let messagesFollowed: Void = followMessages()
        async let accountsFollowed: Void = followAccounts()
        async let categoriesFollowed: Void = followCategories()
        for await list in deps.observeRecurringRulesUseCase.execute() {
            self.list = list
            rebuildRows()
        }
        _ = await (messagesFollowed, accountsFollowed, categoriesFollowed)
    }

    /// The trailing swipe: asks for confirmation first.
    public func requestDelete(_ row: Row) {
        pendingDeletion = row
    }

    /// Delete in the confirmation, for the row it was presented for: the alert clears
    /// `pendingDeletion` as it closes, before its button's action runs. A failure is logged, tracked
    /// and shown as a toast; the rule stays in the list.
    public func confirmDelete(_ row: Row) async {
        pendingDeletion = nil
        do {
            try await deps.deleteRecurringRuleUseCase.execute(id: row.id)
        } catch {
            Logger.shared.error("[RecurringRules] Couldn't delete rule \(row.id): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .recurringRule, operation: .delete)
            showFailure(Strings.Recurring.deleteFailed)
        }
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let calendar: Calendar
    private let locale: Locale
    private let now: () -> Date
    /// The latest rules, accounts and categories; nil until they first arrive.
    @ObservationIgnored private var list: RecurringRuleList?
    @ObservationIgnored private var accounts: [Account]?
    @ObservationIgnored private var categories: [SpendingCategory]?

    // MARK: - Constants

    private enum Constants {
        static let separator = " \u{00B7} "
    }
}

// MARK: - Private Methods

private extension RecurringRulesViewModel {
    func showFailure(_ message: String) {
        toast = Toast(message: message, icon: Icons.Recurring.failure)
    }

    func followMessages() async {
        for await _ in deps.feedback.changes() {
            guard let message = deps.feedback.takeMessage() else { continue }
            showFailure(message)
        }
    }

    func followAccounts() async {
        for await accounts in deps.observeAccountsUseCase.execute() {
            self.accounts = accounts
            rebuildRows()
        }
    }

    func followCategories() async {
        // TODO(KEEP-136): read the stream itself once the use case returns one.
        for await categories in deps.observeCategoriesUseCase.execute().updates() {
            self.categories = categories
            rebuildRows()
        }
    }

    /// Does nothing until the rules, the accounts and the categories have all arrived: a row without them
    /// would show no amount and the wrong name.
    func rebuildRows() {
        guard let list, let accounts, let categories else { return }
        let context = RowContext(
            accounts: Dictionary(accounts.map { ($0.id, $0) }) { first, _ in first },
            categories: Dictionary(categories.map { ($0.id, $0) }) { first, _ in first },
            today: CalendarDay(now(), in: calendar)
        )
        activeRows = list.active.map { row(for: $0, context: context) }
        endedRows = list.ended.map { row(for: $0, context: context) }
        hasLoaded = true
    }

    func row(
        for item: RecurringRuleListItem,
        context: RowContext
    ) -> Row {
        let rule = item.rule
        let category = context.categories[rule.categoryId]
        let account = rule.accountId.flatMap { context.accounts[$0] }
        if rule.amount != nil, account == nil {
            Logger.shared.info("[RecurringRules] Account \(rule.accountId ?? "-") of rule \(rule.id) is gone: its amount isn't shown")
        }
        return Row(
            id: rule.id,
            iconId: category?.icon ?? Self.typeIcon(rule.type),
            title: RecurringRuleNaming.displayName(of: rule, categoryName: category?.name),
            subtitle: subtitle(for: item, today: context.today),
            amountText: rule.amount.flatMap { amount in
                account.map { account in
                    CurrencyFormatter.format(
                        amount: amount.magnitude.decimal,
                        currencyCode: account.currencyCode,
                        locale: locale
                    )
                }
            },
            isAmountHidden: rule.amount != nil && account == nil,
            kind: Self.kind(rule.type),
            isEditable: item.status != .unsupported,
            isEnded: item.status == .ended
        )
    }

    func subtitle(
        for item: RecurringRuleListItem,
        today: CalendarDay
    ) -> String? {
        let rule = item.rule
        var parts = [RepeatFormatting.frequencyText(rule.frequency, interval: rule.interval)]
        switch item.status {
        case .active:
            parts.append(item.nextOccurrence.map { Strings.Recurring.listNext(shortDate($0, today: today)) })
            if rule.addAutomatically {
                parts.append(Strings.Recurring.listAutomatic)
            }
        case .ended:
            parts.append(rule.endDate.map { Strings.Recurring.listEndedOn(shortDate($0, today: today)) })
        case .unsupported:
            // Written by a newer app: its schedule can't be read, so no date is shown.
            break
        }
        let text = parts.compactMap { $0 }.joined(separator: Constants.separator)
        return text.isEmpty ? nil : text
    }

    func shortDate(
        _ day: CalendarDay,
        today: CalendarDay
    ) -> String {
        RepeatFormatting.shortDate(day, today: today, calendar: calendar, locale: locale)
    }

    static func typeIcon(_ type: RecurringRuleType) -> String {
        switch type {
        case .expense: Icons.Recurring.expense
        case .income: Icons.Recurring.income
        case .unsupported: Icons.Recurring.repeat
        }
    }

    static func kind(_ type: RecurringRuleType) -> MoneyKind {
        switch type {
        case .expense: .expense
        case .income: .income
        case .unsupported: .transfer
        }
    }
}

// MARK: - RowContext

/// What every row of one update is built from.
private struct RowContext {
    let accounts: [String: Account]
    let categories: [String: SpendingCategory]
    let today: CalendarDay
}

// MARK: - RecurringRuleNaming

/// How a rule is named in the list and in alerts.
enum RecurringRuleNaming {
    // MARK: - Public Methods

    /// The rule's name, else its category's name, else its type ("Expense").
    static func displayName(
        of rule: RecurringRule,
        categoryName: String?
    ) -> String {
        let name = rule.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { return name }
        if let categoryName, !categoryName.isEmpty { return categoryName }
        return Strings.Common.typeName(rule.type.storedValue)
    }
}
