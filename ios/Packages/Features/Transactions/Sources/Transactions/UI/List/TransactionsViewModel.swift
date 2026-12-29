import AccountsApi
import Analytics
import Assets
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import Foundation
import Observation
import RecurringApi
import SwiftUI
import TransactionsApi

/// The outcome of confirming a draft from the list.
public enum ConfirmDraftResult: Equatable {
    case confirmed
    case needsEditing(id: String)
    case updateFailed
}

public protocol TransactionsViewModelDeps {
    var getTransactionsUseCase: GetTransactionsUseCase { get }
    var getTransactionSummaryUseCase: GetTransactionSummaryUseCase { get }
    var getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase { get }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { get }
    var deleteTransactionUseCase: DeleteTransactionUseCase { get }
    /// Undo after a delete. Without it a delete is final and shows no message.
    var restoreTransactionsUseCase: RestoreTransactionsUseCase? { get }
    var getDraftsUseCase: GetDraftsUseCase { get }
    var observeDraftsUseCase: ObserveDraftsUseCase { get }
    var confirmDraftUseCase: ConfirmDraftUseCase { get }
    var deleteDraftUseCase: DeleteDraftUseCase { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    /// Read only when there are recurring drafts.
    var getRecurringRulesUseCase: GetRecurringRulesUseCase { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var appDateFormatter: AppDateFormatter { get }
    var appCalendar: AppCalendar { get }
    var analytics: any AnalyticsService { get }
}

// The class was at the limit before it moved to @Observable; splitting it is not part of that move.
@MainActor
@Observable
public final class TransactionsViewModel { // swiftlint:disable:this type_body_length
    public typealias Deps = TransactionsViewModelDeps

    // MARK: - Public Variables

    public private(set) var transactions: [CoreDomain.Transaction] = [] {
        didSet { invalidateDerivedState() }
    }
    public private(set) var draftTransactions: [CoreDomain.Transaction] = [] {
        didSet { invalidateDerivedState() }
    }
    public private(set) var isLoading = false
    public private(set) var error: String?
    public var selectedPeriod: SelectedPeriod = .day(Date())
    public private(set) var accounts: [Account] = [] {
        didSet { invalidateDerivedState() }
    }
    public private(set) var categories: [SpendingCategory] = [] {
        didSet { invalidateDerivedState() }
    }
    public var searchQuery: String = "" {
        didSet {
            invalidateDerivedState()
            if searchQuery != oldValue { scheduleSearch() }
        }
    }

    /// The message after a delete, with Undo.
    var toast: Toast?

    public var defaultCurrencyCode: String {
        deps.userDefaultsStorage.defaultCurrencyId
    }

    @ObservationIgnored public lazy var dateSwitcherViewModel: DateSwitcherViewModel = {
        let period = initialSelectedPeriod ?? selectedPeriod
        let appCalendar = deps.appCalendar
        let vm = DateSwitcherViewModel(
            selectedPeriod: period,
            periodFormatter: DatePeriodFormatter(
                day: deps.appDateFormatter.string(fromDay:),
                month: deps.appDateFormatter.string(fromMonth:year:)
            ),
            calendar: PeriodCalendar { appCalendar.calendar },
            availablePeriods: Constants.availablePeriods
        )
        setupDateSwitcherSubscription(vm)
        return vm
    }()

    /// The period's transactions that match `searchQuery`, or all of them when the query is empty.
    ///
    /// The store matches the title, note, tags, category name, account names and the amount, ignoring
    /// case and accents (``TransactionPredicate/text``). Until the first results of a query arrive, the
    /// previous results, or the whole list, stay on screen.
    public var filteredTransactions: [CoreDomain.Transaction] {
        cached(\.filteredTransactions, make: makeFilteredTransactions)
    }

    /// The rows ``filteredTransactions`` make.
    ///
    /// The parts of a split merge into one row, except under a category filter, where Overview's
    /// drill-down lists only the parts in that category, and for a split that search matched only in
    /// part (``SplitRowMerger``).
    var listItems: [TransactionListItem] {
        cached(\.listItems, make: makeListItems)
    }

    /// The day sections of `listItems`, newest first.
    public var sections: [TransactionSectionViewModel] {
        cached(\.sections, make: makeSections)
    }

    /// The draft section shown above the date-grouped transactions.
    ///
    /// `nil` when there are no drafts, or while a search query is entered: results cover the period's
    /// transactions only.
    public var draftSection: TransactionSectionViewModel? {
        cached(\.draftSection, make: makeDraftSection)
    }

    /// The running search, if any (tests await it).
    @ObservationIgnored private(set) var searchTask: Task<Void, Never>?
    /// The running load of the list, its totals and drafts, if any (tests await it).
    @ObservationIgnored private(set) var loadTask: Task<Void, Never>?

    // MARK: - Search

    /// Whether the search field is shown, from the search button until ✕.
    public private(set) var isSearchActive = false

    /// Whether the query has text: the list shows results and the summary shows their count.
    public var hasSearchQuery: Bool {
        !trimmedSearchQuery.isEmpty
    }

    /// The number of rows matching the query in the current period. A merged split counts once.
    public var searchResultCount: Int {
        listItems.count
    }

    public func startSearch() {
        isSearchActive = true
    }

    /// Ends the search, clearing the query and bringing back the full list.
    public func endSearch() {
        searchQuery = ""
        isSearchActive = false
    }

    private func makeSections() -> [TransactionSectionViewModel] {
        let accountsDict = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        let categoriesDict = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })

        let grouped = Dictionary(grouping: listItems) { item in
            Calendar.current.startOfDay(for: item.transaction.date)
        }

        return grouped
            .sorted { $0.key > $1.key }
            .map { date, items in
                let sortedItems = items.sorted { lhs, rhs in
                    let (lhs, rhs) = (lhs.transaction, rhs.transaction)
                    return lhs.date != rhs.date ? lhs.date > rhs.date : lhs.id > rhs.id
                }
                let sortedTransactions = sortedItems.map(\.transaction)

                let rowViewModels: [TransactionRowViewModel] = sortedItems.compactMap { item in
                    let transaction = item.transaction
                    let currencyAccountId: String = {
                        switch transaction.type {
                        case .income: return transaction.toAccountId
                        case .expense: return transaction.fromAccountId
                        case .transfer:
                            if let selectedId = selectedAccountId, transaction.toAccountId == selectedId {
                                return transaction.toAccountId
                            }
                            return transaction.fromAccountId
                        }
                    }()
                    guard let currencyAccount: Account = accountsDict[currencyAccountId] else { return nil }
                    let currencyCode = currencyAccount.currencyCode

                    let accountName: String
                    let secondaryAccountName: String?
                    let formattedToAmount: String?
                    if transaction.type == .transfer {
                        if let selectedAccountId {
                            let oppositeId = transaction.fromAccountId == selectedAccountId
                                ? transaction.toAccountId
                                : transaction.fromAccountId
                            accountName = accountsDict[oppositeId]?.name ?? ""
                            secondaryAccountName = nil
                            formattedToAmount = nil
                        } else {
                            accountName = accountsDict[transaction.fromAccountId]?.name ?? ""
                            secondaryAccountName = accountsDict[transaction.toAccountId]?.name ?? ""
                            let fromCurrency = accountsDict[transaction.fromAccountId]?.currencyCode ?? ""
                            let toCurrency = accountsDict[transaction.toAccountId]?.currencyCode ?? ""
                            formattedToAmount = fromCurrency != toCurrency
                                ? CurrencyFormatter.format(amount: transaction.toAmount.decimal, currencyCode: toCurrency)
                                : nil
                        }
                    } else {
                        accountName = currencyAccount.name
                        secondaryAccountName = nil
                        formattedToAmount = nil
                    }

                    let category = transaction.categoryId.flatMap { categoriesDict[$0] }
                    let categoryName = category?.name
                    let categoryIcon = category?.icon

                    return TransactionRowViewModel(
                        transaction: transaction,
                        currencyCode: currencyCode,
                        accountName: accountName,
                        categoryName: categoryName,
                        categoryIcon: categoryIcon,
                        isSplit: item.isSplit,
                        selectedAccountId: selectedAccountId,
                        secondaryAccountName: secondaryAccountName,
                        formattedToAmount: formattedToAmount
                    )
                }

                let defaultCurrency = defaultCurrencyCode
                let sectionTotal = sortedTransactions.reduce(Decimal.zero) { sum, transaction in
                    let (signedAmount, currencyCode) = calculateTransactionAmount(
                        transaction,
                        selectedAccountId: selectedAccountId,
                        defaultCurrency: defaultCurrency
                    )
                    return sum + convertToDefault(signedAmount, from: currencyCode, defaultCurrency: defaultCurrency)
                }
                return TransactionSectionViewModel(
                    date: date,
                    rowViewModels: rowViewModels,
                    totalAmount: Amount(sectionTotal),
                    currencyCode: defaultCurrency,
                    formatDay: deps.appDateFormatter.string(fromDay:)
                )
            }
    }

    private func makeDraftSection() -> TransactionSectionViewModel? {
        guard !draftTransactions.isEmpty, !hasSearchQuery else { return nil }

        let accountsDict = Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
        let categoriesDict = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0) })

        let sorted = draftTransactions.sorted { $0.date > $1.date }

        let rowViewModels: [TransactionRowViewModel] = sorted.map { transaction in
            let currencyAccountId: String = {
                switch transaction.type {
                case .income: return transaction.toAccountId
                case .expense: return transaction.fromAccountId
                case .transfer:
                    if let selectedId = selectedAccountId, transaction.toAccountId == selectedId {
                        return transaction.toAccountId
                    }
                    return transaction.fromAccountId
                }
            }()
            // A bare Siri draft has no account until it is interpreted, and one Siri gave up on (or
            // whose account was deleted) may not have one either. It is listed all the same, without
            // an amount (`hidesAmount` below), so it can be opened, finished or deleted; the empty
            // currency code only reaches the hidden amount.
            let currencyAccount = accountsDict[currencyAccountId]
            let currencyCode = currencyAccount?.currencyCode ?? ""

            let accountName: String
            let secondaryAccountName: String?
            let formattedToAmount: String?
            if transaction.type == .transfer {
                if let selectedAccountId {
                    let oppositeId = transaction.fromAccountId == selectedAccountId
                        ? transaction.toAccountId
                        : transaction.fromAccountId
                    accountName = accountsDict[oppositeId]?.name ?? ""
                    secondaryAccountName = nil
                    formattedToAmount = nil
                } else {
                    accountName = accountsDict[transaction.fromAccountId]?.name ?? ""
                    secondaryAccountName = accountsDict[transaction.toAccountId]?.name ?? ""
                    let fromCurrency = accountsDict[transaction.fromAccountId]?.currencyCode ?? ""
                    let toCurrency = accountsDict[transaction.toAccountId]?.currencyCode ?? ""
                    formattedToAmount = fromCurrency != toCurrency
                        ? CurrencyFormatter.format(amount: transaction.toAmount.decimal, currencyCode: toCurrency)
                        : nil
                }
            } else {
                accountName = currencyAccount?.name ?? ""
                secondaryAccountName = nil
                formattedToAmount = nil
            }

            let category = transaction.categoryId.flatMap { categoriesDict[$0] }
            let categoryName = category?.name
            let categoryIcon = category?.icon

            var row = TransactionRowViewModel(
                transaction: transaction,
                currencyCode: currencyCode,
                accountName: accountName,
                categoryName: categoryName,
                categoryIcon: categoryIcon,
                selectedAccountId: selectedAccountId,
                secondaryAccountName: secondaryAccountName,
                formattedToAmount: formattedToAmount
            )
            if let draft = draftDetails[transaction.id] {
                DraftRowOrigin.apply(to: &row, draft: draft, rule: draft.recurrence.flatMap { draftRules[$0.ruleId] })
            }
            if currencyAccount == nil {
                row.hidesAmount = true
            }
            return row
        }

        guard !rowViewModels.isEmpty else { return nil }

        return TransactionSectionViewModel(
            draftsTitle: Strings.Transactions.drafts,
            rowViewModels: rowViewModels
        )
    }
    
    /// The net amount of all displayed transactions, from the store's summary of the same query.
    ///
    /// On an account's list the amount is in that account's currency, with no conversion. Otherwise
    /// it is converted to the default currency.
    public var netAmount: Amount {
        Amount(displayedTotals.income + displayedTotals.expenses)
    }

    /// Money in among the displayed transactions (positive), in `summaryCurrencyCode`.
    public var incomeAmount: Amount {
        Amount(displayedTotals.income)
    }

    /// Money out among the displayed transactions (negative), in `summaryCurrencyCode`.
    public var expensesAmount: Amount {
        Amount(displayedTotals.expenses)
    }

    /// The currency of the summary totals.
    ///
    /// On an account's list that is the account's currency, otherwise the default currency.
    public var summaryCurrencyCode: String {
        if let selectedAccountId, let selectedAccount = accountsDict[selectedAccountId] {
            return selectedAccount.currencyCode
        }
        return defaultCurrencyCode
    }

    // MARK: - Constructors

    nonisolated public init(
        deps: Deps,
        selectedAccountId: String? = nil,
        selectedCategoryIds: Set<String>? = nil,
        initialSelectedPeriod: SelectedPeriod? = nil
    ) {
        self.deps = deps
        self.selectedAccountId = selectedAccountId
        self.selectedCategoryIds = selectedCategoryIds
        self.initialSelectedPeriod = initialSelectedPeriod
    }

    // MARK: - Public Methods

    /// Loads the list, then reloads it after every change until the calling task is cancelled.
    ///
    /// The screen calls it from `.task`, so it runs again each time the screen reappears.
    public func activate() async {
        // Once: on a later appearance the user's own period stays.
        if !hasAppliedInitialPeriod {
            hasAppliedInitialPeriod = true
            if let initialSelectedPeriod {
                selectedPeriod = initialSelectedPeriod
            }
        }
        // Opened before the load, so a change made while it runs isn't missed.
        let transactionChanges = deps.observeTransactionsUseCase.execute()
        let draftChanges = deps.observeDraftsUseCase.execute()
        let formatChanges = deps.appDateFormatter.formatUpdates()
        // The current transactions are taken before the load reads the store, so every value after them is a
        // change. Skipping the first value later instead could skip a change that replaced it in the buffer.
        // The drafts' first value can be slow to come, so it isn't waited for: it reloads the drafts once more.
        _ = await transactionChanges.first { _ in true }
        async let transactionsFollowed: Void = followDebounced(transactionChanges) { [weak self] in
            await self?.refresh()
        }
        async let draftsFollowed: Void = followDebounced(draftChanges) { [weak self] in
            self?.reloadDrafts()
        }
        async let formatFollowed: Void = followDateFormat(formatChanges)
        async let calendarFollowed: Void = followCalendarChanges()
        await refresh()
        _ = await (transactionsFollowed, draftsFollowed, formatFollowed, calendarFollowed)
    }

    /// Reloads the transactions, for example when navigating back after adding one.
    ///
    /// It also refreshes accounts and categories. A newly added split may reference an account created
    /// in the same session, and without it the row would be filtered out of `sections`, leaving a
    /// non-zero section total with no visible rows.
    public func refresh() async {
        await loadAccountsAndCategories()
        await reload()
    }

    /// Validates the draft as a non-draft transaction; updates it or signals navigation to edit.
    public func confirmDraft(id: String) async -> ConfirmDraftResult {
        guard let draft = draftTransactions.first(where: { $0.id == id }) else {
            return .updateFailed
        }
        let accounts = accountsDict
        guard TransactionValidation.isValidAsNonDraft(draft, accountCurrencyCode: { accounts[$0]?.currencyCode }) else {
            return .needsEditing(id: id)
        }

        var finalized = draft
        finalized.isDraft = false
        finalized.updatedAt = Date()

        do {
            try await deps.confirmDraftUseCase.execute(transaction: finalized)
            await reload()
            return .confirmed
        } catch {
            Logger.shared.error("[TransactionsViewModel] Can't confirm draft \(id): \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .transaction, operation: .save)
            self.error = error.localizedDescription
            return .updateFailed
        }
    }
    
    /// Deletes the transaction, split or draft with `id`.
    ///
    /// The id of a split row deletes every part of the split. Drafts are stored apart, so the id of
    /// one of the drafts deletes that draft. With `restoreTransactionsUseCase` a deleted transaction or
    /// split can be brought back from ``toast``; a draft can't.
    public func deleteTransaction(id: String) {
        let isDraft = draftTransactions.contains { $0.id == id }
        let splitGroupId = listItems.first { $0.isSplit && $0.transaction.id == id }?.transaction.groupId
        Task { @MainActor in
            do {
                if isDraft {
                    try await deps.deleteDraftUseCase.execute(id: id)
                } else {
                    let undoable = try await undoableTransactions(id: id, splitGroupId: splitGroupId)
                    if let splitGroupId {
                        try await deps.deleteTransactionUseCase.execute(groupId: splitGroupId)
                    } else {
                        try await deps.deleteTransactionUseCase.execute(id: id)
                    }
                    if !undoable.isEmpty { toast = undoToast(for: undoable) }
                }
            } catch {
                Logger.shared.error("[TransactionsViewModel] Can't delete \(id): \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .transaction, operation: .delete)
                self.error = error.localizedDescription
            }
            await reload()
        }
    }

    // MARK: - Private Methods

    private var accountsDict: [String: Account] {
        Dictionary(uniqueKeysWithValues: accounts.map { ($0.id, $0) })
    }

    private var trimmedSearchQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The store's summary of what ``filteredTransactions`` shows.
    ///
    /// It is the search's while its results are shown, otherwise the list's.
    private var displayedSummary: TransactionSummary {
        guard hasSearchQuery, let searchResults else { return listSummary }
        return searchResults.summary
    }

    /// The signed totals of ``displayedSummary`` in ``summaryCurrencyCode``.
    ///
    /// Each currency's totals are converted, then summed as exact decimals. Transfers count only on an
    /// account's list, because the summary is relative to that account.
    private var displayedTotals: Totals {
        cached(\.totals, make: makeDisplayedTotals)
    }

    private func makeDisplayedTotals() -> Totals {
        let targetCurrency = summaryCurrencyCode
        let isAccountList = selectedAccountId != nil
        return displayedSummary.totals.reduce((income: Decimal.zero, expenses: Decimal.zero)) { totals, currencyTotals in
            // On an account's list amounts are already in its currency. A nil currency (the account is
            // gone) counts as the target currency, as an unknown account's amount always did.
            let currencyCode = currencyTotals.currencyCode ?? targetCurrency
            let income = isAccountList
                ? currencyTotals.income.decimal
                : convertToDefault(currencyTotals.income, from: currencyCode, defaultCurrency: targetCurrency)
            let expense = isAccountList
                ? currencyTotals.expense.decimal
                : convertToDefault(currencyTotals.expense, from: currencyCode, defaultCurrency: targetCurrency)
            return (totals.income + income, totals.expenses - expense)
        }
    }


    private var currencyRatesByCode: [String: Double] {
        Dictionary(uniqueKeysWithValues: currencies.map { ($0.id, $0.exchangeRate) })
    }

    // MARK: - Private Variables

    private let deps: Deps
    /// The shown drafts by id (spoken text, recurrence, interpretation state) for their rows.
    @ObservationIgnored private var draftDetails: [String: TransactionDraft] = [:]
    @ObservationIgnored private var draftRules: [String: RecurringRule] = [:]
    private let selectedAccountId: String?
    private let selectedCategoryIds: Set<String>?
    private let initialSelectedPeriod: SelectedPeriod?
    @ObservationIgnored private var hasAppliedInitialPeriod = false
    /// The store's summary of `transactions` (same predicates, relative to `selectedAccountId`).
    private var listSummary: TransactionSummary = .empty {
        didSet { invalidateDerivedState() }
    }
    /// The store's matches for `searchQuery` and their summary; nil until the first search for it finishes.
    private var searchResults: SearchResults? {
        didSet { invalidateDerivedState() }
    }
    /// Counts loads; a load applies its results only while it is the latest.
    @ObservationIgnored private var loadGeneration = 0
    /// The drafts reload started by the last draft change (`reloadDrafts()`).
    @ObservationIgnored private var draftsReloadTask: Task<Void, Never>?
    private var currencies: [Currency] = [] {
        didSet { invalidateDerivedState() }
    }

    // MARK: - Derived state cache

    typealias Totals = (income: Decimal, expenses: Decimal)

    /// The drafts a load shows and the rules of the recurring ones.
    struct DraftsSnapshot {
        let drafts: [TransactionDraft]
        let rules: [String: RecurringRule]
    }

    /// A search's matches and their summary, shown together.
    struct SearchResults {
        let transactions: [CoreDomain.Transaction]
        let summary: TransactionSummary
    }

    /// What a search reads. Its result is shown only while the list's predicates and the query are
    /// still these.
    struct SearchRequest: Equatable {
        let predicates: [TransactionPredicate]
        let query: String
    }

    /// Values derived from transactions, accounts, categories, currencies and the query.
    ///
    /// The screen reads them several times per render, so they are built once and kept until an input
    /// changes.
    private struct DerivedState {
        var filteredTransactions: [CoreDomain.Transaction]?
        var listItems: [TransactionListItem]?
        var sections: [TransactionSectionViewModel]?
        var draftSection: TransactionSectionViewModel??
        var totals: Totals?
    }

    @ObservationIgnored private var derivedState = DerivedState()
    /// Bumped with every invalidation.
    ///
    /// A cache hit reads none of the inputs, so observation follows the cached values through this.
    private(set) var derivedRevision = 0

    private func cached<Value>(_ keyPath: WritableKeyPath<DerivedState, Value?>, make: () -> Value) -> Value {
        _ = derivedRevision
        if let value = derivedState[keyPath: keyPath] { return value }
        let value = make()
        derivedState[keyPath: keyPath] = value
        return value
    }

    private func invalidateDerivedState() {
        derivedState = DerivedState()
        derivedRevision &+= 1
    }

    // MARK: - Constants

    private enum Constants {
        static let availablePeriods: [DatePeriod] = [.day, .week, .month, .year, .custom, .allTime]
        static let changeDebounce: Duration = .milliseconds(300)
        static let undoDuration: TimeInterval = 5
    }
}

// MARK: - Private Methods

private extension TransactionsViewModel {
    /// What Undo would bring back: every stored part of a split, also those the list's filters hide.
    func undoableTransactions(
        id: String,
        splitGroupId: String?
    ) async throws -> [CoreDomain.Transaction] {
        guard deps.restoreTransactionsUseCase != nil else { return [] }
        if let splitGroupId {
            return try await deps.getTransactionsUseCase.execute(predicates: [.groupId(splitGroupId)])
        }
        return try await deps.getTransactionsUseCase.execute(ids: [id])
    }

    func undoToast(
        for transactions: [CoreDomain.Transaction],
        message: String = Strings.Transactions.deleted
    ) -> Toast {
        Toast(
            message: message,
            actionTitle: Strings.Transactions.undo,
            actionAccessibilityIdentifier: UITestIdentifiers.Transactions.undoButton,
            duration: Constants.undoDuration
        ) { [weak self] in
            Task { await self?.restore(transactions) }
        }
    }

    /// Brings deleted transactions back. A failed Undo offers Undo again.
    func restore(_ transactions: [CoreDomain.Transaction]) async {
        do {
            try await deps.restoreTransactionsUseCase?.execute(transactions)
        } catch {
            Logger.shared.error("[TransactionsViewModel] Can't restore deleted transactions: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .transaction, operation: .save)
            toast = undoToast(for: transactions, message: Strings.Transactions.undoError)
        }
        await reload()
    }

    func makeFilteredTransactions() -> [CoreDomain.Transaction] {
        guard hasSearchQuery else { return transactions }
        return searchResults?.transactions ?? transactions
    }

    func makeListItems() -> [TransactionListItem] {
        guard selectedCategoryIds == nil else {
            return filteredTransactions.map { TransactionListItem(transaction: $0, isSplit: false) }
        }
        let isSearchResult = hasSearchQuery && searchResults != nil
        return SplitRowMerger.items(
            filteredTransactions,
            completeCounts: isSearchResult ? SplitRowMerger.partCounts(transactions) : nil,
            calendar: .current
        )
    }

    static func categoryPredicate(_ categoryIds: Set<String>) -> TransactionPredicate {
        if categoryIds.count == 1, let categoryId = categoryIds.first {
            return .categoryId(categoryId)
        }
        return .categoryIdIn(categoryIds)
    }

    /// Returns what the list shows for the period, account and category filters, as predicates the store evaluates.
    func listPredicates() -> [TransactionPredicate] {
        let (startDate, endDate) = selectedPeriod.dateRange(calendar: deps.appCalendar.calendar)
        var predicates: [TransactionPredicate] = [
            .dateInRange(from: startDate, to: endDate),
            .isDraft(false)
        ]
        if let accountId = selectedAccountId {
            predicates.append(.accountId(accountId))
        }
        if let categoryIds = selectedCategoryIds {
            predicates.append(Self.categoryPredicate(categoryIds))
        }
        return predicates
    }

    var currentSearchRequest: SearchRequest {
        SearchRequest(predicates: listPredicates(), query: trimmedSearchQuery)
    }

    /// Starts a store search for the current query and list, replacing one still running.
    ///
    /// An empty query clears the results at once, so a search still running can't bring them back.
    @discardableResult
    func scheduleSearch() -> Task<Void, Never>? {
        searchTask?.cancel()
        let request = currentSearchRequest
        guard !request.query.isEmpty else {
            searchTask = nil
            searchResults = nil
            return nil
        }
        let task = Task { [weak self] in
            guard let self else { return }
            await self.runSearch(request)
        }
        searchTask = task
        return task
    }

    /// Loads the list's transactions that match the request's query, with their summary.
    ///
    /// The results are shown unless the query or the list changed meanwhile. A failed search keeps the
    /// results on screen and is logged; no error UI is designed for it.
    func runSearch(_ request: SearchRequest) async {
        do {
            let predicates = request.predicates + [.text(request.query)]
            let found = try await deps.getTransactionsUseCase.execute(predicates: predicates)
            let summary = try await deps.getTransactionSummaryUseCase.execute(predicates: predicates, relativeTo: selectedAccountId)
            guard !Task.isCancelled, request == currentSearchRequest else {
                Logger.shared.info("[TransactionsViewModel] Dropped the result of a replaced search")
                return
            }
            searchResults = SearchResults(transactions: found, summary: summary)
        } catch is CancellationError {
            // A newer query replaced this one, or the screen went away: keep what is shown.
            Logger.shared.info("[TransactionsViewModel] Search cancelled")
        } catch {
            Logger.shared.error("[TransactionsViewModel] Search failed: \(error)")
        }
    }

    /// Starts a load of the list, its summary and the drafts, replacing (cancelling) one still running.
    @discardableResult
    func startLoad() -> Task<Void, Never> {
        loadTask?.cancel()
        loadGeneration += 1
        let generation = loadGeneration
        let task = Task { [weak self] in
            guard let self else { return }
            await self.performLoad(generation: generation)
        }
        loadTask = task
        return task
    }

    /// Loads the list and returns once what is shown is current.
    ///
    /// Every load goes through here. It replaces the previous one and is cancelled with its caller, for
    /// example the screen's `.task`. When a newer load replaced this one, it waits for that one too.
    func reload() async {
        let task = startLoad()
        await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
        var awaited = task
        while !Task.isCancelled, let latest = loadTask, latest != awaited {
            awaited = latest
            await latest.value
        }
    }

    func performLoad(generation: Int) async {
        isLoading = true
        error = nil

        do {
            let predicates = listPredicates()
            let fetched = try await deps.getTransactionsUseCase.execute(predicates: predicates)
            let summary = try await deps.getTransactionSummaryUseCase.execute(predicates: predicates, relativeTo: selectedAccountId)
            let allTimeBounds = selectedPeriod == .allTime
                ? try await deps.getTransactionDateBoundsUseCase.execute(predicates: predicates)
                : nil
            try ensureCurrent(generation)
            transactions = fetched
            listSummary = summary
            if selectedPeriod == .allTime {
                dateSwitcherViewModel.allTimeBounds = allTimeBounds
            }
            if hasSearchQuery {
                await scheduleSearch()?.value
            }
        } catch is CancellationError {
            endCancelledLoad(generation, what: "transactions")
            return
        } catch {
            guard generation == loadGeneration else { return endCancelledLoad(generation, what: "transactions") }
            Logger.shared.error("[TransactionsViewModel] Can't load transactions: \(error)")
            self.error = error.localizedDescription
            transactions = []
            listSummary = .empty
            if selectedPeriod == .allTime {
                // Bounds from an earlier load would title an empty list; the title reads "All time".
                dateSwitcherViewModel.allTimeBounds = nil
            }
        }

        do {
            let drafts = try await fetchDrafts()
            try ensureCurrent(generation)
            applyDrafts(drafts)
        } catch is CancellationError {
            endCancelledLoad(generation, what: "drafts")
            return
        } catch {
            guard generation == loadGeneration else { return endCancelledLoad(generation, what: "drafts") }
            Logger.shared.error("[TransactionsViewModel] Can't load drafts: \(error)")
            applyDrafts(DraftsSnapshot(drafts: [], rules: [:]))
        }

        isLoading = false
    }

    /// Checks that `generation` is still the latest load.
    ///
    /// - Throws: `CancellationError` when this load was cancelled or a newer one replaced it.
    func ensureCurrent(_ generation: Int) throws {
        if generation != loadGeneration || Task.isCancelled {
            throw CancellationError()
        }
    }

    /// Ends the state of a cancelled load.
    ///
    /// A cancelled load keeps what is shown. A replaced one leaves the state, and the spinner, to the
    /// newer load. One cancelled with the screen ends the spinner, and the next appearance reloads.
    func endCancelledLoad(_ generation: Int, what: String) {
        guard generation == loadGeneration else {
            Logger.shared.info("[TransactionsViewModel] Loading \(what) replaced by a newer load")
            return
        }
        Logger.shared.info("[TransactionsViewModel] Loading \(what) cancelled")
        isLoading = false
    }

    /// Reads the drafts the list shows.
    ///
    /// Drafts are local-only and stored apart from transactions (ADR 0037), so the list's account and
    /// category filters are applied here. Recurring drafts come with their rules, for the row's
    /// frequency ("Weekly · Food & Drink").
    func fetchDrafts() async throws -> DraftsSnapshot {
        let drafts = try await deps.getDraftsUseCase.execute()
            .filter { draft in
                guard let accountId = selectedAccountId else { return true }
                return draft.transaction.fromAccountId == accountId || draft.transaction.toAccountId == accountId
            }
            .filter { draft in
                guard let categoryIds = selectedCategoryIds else { return true }
                return draft.transaction.categoryId.map(categoryIds.contains) ?? false
            }
            .sorted { $0.transaction.date > $1.transaction.date }
        return DraftsSnapshot(drafts: drafts, rules: try await rulesOfRecurringDrafts(drafts))
    }

    /// Returns the rules of the recurring drafts by id.
    ///
    /// A rule that can't be read shows its drafts without the frequency, like a deleted rule. The
    /// failure is logged and tracked.
    func rulesOfRecurringDrafts(_ drafts: [TransactionDraft]) async throws -> [String: RecurringRule] {
        guard drafts.contains(where: { $0.recurrence != nil }) else { return [:] }
        do {
            let list = try await deps.getRecurringRulesUseCase.execute()
            return Dictionary((list.active + list.ended).map { ($0.rule.id, $0.rule) }) { first, _ in first }
        } catch is CancellationError {
            Logger.shared.info("[TransactionsViewModel] Loading the drafts' rules cancelled")
            throw CancellationError()
        } catch {
            Logger.shared.error("[TransactionsViewModel] Can't load the recurring drafts' rules: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .recurringRule, operation: .read)
            return [:]
        }
    }

    /// Shows `snapshot`, setting the details first so the rebuilt draft section sees them.
    func applyDrafts(_ snapshot: DraftsSnapshot) {
        draftDetails = Dictionary(snapshot.drafts.map { ($0.id, $0) }) { first, _ in first }
        draftRules = snapshot.rules
        draftTransactions = snapshot.drafts.map(\.transaction)
    }

    /// Runs `load`; on failure logs it and returns an empty list.
    func listOrEmpty<Element>(
        _ name: String,
        _ load: () async throws -> [Element]
    ) async -> [Element] {
        do {
            return try await load()
        } catch is CancellationError {
            Logger.shared.info("[TransactionsViewModel] Loading \(name) cancelled")
        } catch {
            Logger.shared.error("[TransactionsViewModel] Can't load \(name): \(error)")
        }
        return []
    }

    private func loadAccountsAndCategories() async {
        async let accountsTask = Task {
            await listOrEmpty("accounts") { try await deps.getAccountsUseCase.execute() }
        }
        async let categoriesTask = Task {
            await listOrEmpty("categories") { try await deps.getCategoriesUseCase.execute() }
        }
        async let currenciesTask = Task {
            await listOrEmpty("currencies") { try await deps.getCurrenciesUseCase.execute() }
        }

        let accountsResult = await accountsTask.value
        let categoriesResult = await categoriesTask.value
        let currenciesResult = await currenciesTask.value

        self.accounts = accountsResult
        self.categories = categoriesResult
        self.currencies = currenciesResult
    }
    
    /// Runs `action` once `changes` has been quiet for a moment.
    private func followDebounced<Element: Sendable>(
        _ changes: AsyncStream<Element>,
        action: @escaping @MainActor () async -> Void
    ) async {
        var waiting: Task<Void, Never>?
        for await _ in changes {
            waiting?.cancel()
            waiting = Task {
                do {
                    try await Task.sleep(for: Constants.changeDebounce)
                } catch {
                    // A newer change restarted the wait, or the screen went away.
                    return
                }
                // Unstructured: a later change must not cancel a reload already running.
                Task { await action() }
            }
        }
        waiting?.cancel()
    }

    /// Reloads only the drafts, after they changed.
    private func reloadDrafts() {
        // A newer change replaces a reload still running, so an older result can't land last.
        draftsReloadTask?.cancel()
        draftsReloadTask = Task {
            do {
                let drafts = try await fetchDrafts()
                try Task.checkCancellation()
                applyDrafts(drafts)
            } catch is CancellationError {
                Logger.shared.info("[TransactionsViewModel] Reloading drafts after a change cancelled")
            } catch {
                Logger.shared.error("[TransactionsViewModel] Can't reload drafts after a change: \(error)")
                deps.analytics.trackError(layer: .presentation, error: error, entityType: .transaction, operation: .read)
            }
        }
    }

    /// Section headers are formatted with `appDateFormatter`; rebuild them when the format changes.
    ///
    /// The current format, which the stream starts with, is applied too: it resets the derived cache,
    /// which a covered screen's missed change needs on return.
    private func followDateFormat(_ changes: AsyncStream<AppDateFormat>) async {
        for await _ in changes {
            invalidateDerivedState()
        }
    }

    /// The first day of the week moves the selected week and its range; the switcher rebases onto it.
    ///
    /// The current calendar, which the stream starts with, rebases to a no-op, and applies a change
    /// that happened while the screen was covered on return.
    private func followCalendarChanges() async {
        for await _ in deps.appCalendar.calendarUpdates() {
            dateSwitcherViewModel.calendarDidChange()
        }
    }

    private func setupDateSwitcherSubscription(_ vm: DateSwitcherViewModel) {
        vm.onPeriodChange = { [weak self] newPeriod in
            // Only update if different to avoid infinite loops
            guard let self, self.selectedPeriod != newPeriod else { return }
            self.selectedPeriod = newPeriod
            // Synchronously, so a load for the old period is cancelled before it can apply.
            self.startLoad()
        }
    }

    /// Returns the signed amount of one transaction and the currency code of its account.
    ///
    /// Expenses are negative and incomes positive. Transfers count only relative to `selectedAccountId`:
    /// money moving between accounts is not a change when no account is selected.
    private func calculateTransactionAmount(
        _ transaction: CoreDomain.Transaction,
        selectedAccountId: String?,
        defaultCurrency: String
    ) -> (Amount, String) {
        if transaction.type == .transfer {
            guard let selectedAccountId = selectedAccountId else {
                return (.zero, defaultCurrency)
            }

            if transaction.fromAccountId == selectedAccountId {
                let currencyCode = accountsDict[transaction.fromAccountId]?.currencyCode ?? defaultCurrency
                return (-transaction.fromAmount, currencyCode)
            }

            if transaction.toAccountId == selectedAccountId {
                let currencyCode = accountsDict[transaction.toAccountId]?.currencyCode ?? defaultCurrency
                return (transaction.toAmount, currencyCode)
            }

            // The list is filtered to the selected account, so a transfer always involves it.
            return (.zero, defaultCurrency)
        }

        switch transaction.type {
        case .expense:
            let currencyCode = accountsDict[transaction.fromAccountId]?.currencyCode ?? defaultCurrency
            return (-transaction.fromAmount, currencyCode)
        case .income:
            let currencyCode = accountsDict[transaction.toAccountId]?.currencyCode ?? defaultCurrency
            return (transaction.toAmount, currencyCode)
        case .transfer:
            return (.zero, defaultCurrency)
        }
    }

    /// Converts `amount` from `sourceCurrencyCode` to the default currency.
    ///
    /// The rate is "amount in source per 1 default", so amountInDefault = amountInSource / rate.
    private func convertToDefault(_ amount: Amount, from sourceCurrencyCode: String, defaultCurrency: String) -> Decimal {
        if sourceCurrencyCode == defaultCurrency { return amount.decimal }
        let rate = currencyRatesByCode[sourceCurrencyCode] ?? 1.0
        guard rate > 0 else { return amount.decimal }
        return amount.decimal / Decimal(shortest: rate)
    }
}
