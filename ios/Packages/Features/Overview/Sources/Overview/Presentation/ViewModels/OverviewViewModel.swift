import AccountsApi
import Assets
import CategoriesApi
import CombineCompat
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import Foundation
import Observation
import SwiftUI
import TransactionsApi

/// Which chart the root Overview shows. Remembered across launches.
public enum OverviewChartMode: String, Sendable {
    case donut
    case line
}

public protocol OverviewViewModelDeps {
    var getCategoryTotalsUseCase: GetCategoryTotalsUseCase { get }
    var getAccountBalancesUseCase: GetAccountBalancesUseCase { get }
    var getTopLevelCategoriesUseCase: GetTopLevelCategoriesUseCase { get }
    var getSubcategoriesUseCase: GetSubcategoriesUseCase { get }
    var getCategoriesUseCase: GetCategoriesUseCase { get }
    var getCurrenciesUseCase: GetCurrenciesUseCase { get }
    var getAccountsUseCase: GetAccountsUseCase { get }
    var getTransactionDateBoundsUseCase: GetTransactionDateBoundsUseCase { get }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { get }
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    var appDateFormatter: AppDateFormatter { get }
    var appCalendar: AppCalendar { get }
}

@MainActor
@Observable
public final class OverviewViewModel {
    public typealias Deps = OverviewViewModelDeps

    // MARK: - Public Variables

    public private(set) var breakdown: CategoryBreakdown = .empty
    public private(set) var trends: TrendsData = .empty
    public private(set) var isLoading = false
    /// `true` once a load for the current chart mode has completed (even an empty one), so later
    /// refreshes don't flash a spinner. Reset when the chart mode changes.
    public private(set) var hasLoaded = false
    public private(set) var error: String?
    public var selectedPeriod: SelectedPeriod
    public private(set) var selectedType: CategoryType = .expense
    public private(set) var chartMode: OverviewChartMode = .donut
    public private(set) var hiddenTrendLines: Set<TrendLine> = []
    /// Rows whose subcategories have spending in the period: tapping them drills down. Other rows
    /// open their transactions directly.
    public private(set) var drillDownCategoryIds: Set<String> = []
    /// On a drill-down: the parent and all its subcategories, for "Show all transactions".
    public private(set) var parentSubtreeCategoryIds: Set<String> = []
    /// The donut slice the user tapped (`CategoryBreakdown.Slice.id`); `nil` shows the period total.
    ///
    /// Every load clears it: a new period, type or chart mode, returning to the screen, and a change in the
    /// data the figures come from.
    public private(set) var selectedSliceId: String?

    /// `true` when showing the root overview (top-level categories). Drill-down screens hide the
    /// Expenses / Income switch and the chart mode toggle, and always show the donut.
    public var isRootLevel: Bool { parentCategoryId == nil }

    public var showsLineChart: Bool { isRootLevel && chartMode == .line }

    public var categorySpendings: [CategorySpending] { breakdown.rows.map(\.spending) }

    public var totalAmount: Amount { breakdown.total }

    var selectedSlice: CategoryBreakdown.Slice? {
        selectedSliceId.flatMap(breakdown.slice(id:))
    }

    /// The "By category" rows in list order: a selected slice's rows move to the top.
    var displayedRows: [CategoryBreakdown.Row] {
        breakdown.orderedRows(selecting: selectedSlice)
    }

    /// The rows drawn bigger: the selected category's, or every row grouped into a selected Other.
    var highlightedRowIds: Set<String> {
        guard let selectedSlice else { return [] }
        return Set(breakdown.sliceRows(selectedSlice).map(\.id))
    }

    public var visibleTrendLines: [TrendLine] {
        TrendLine.allCases.filter { !hiddenTrendLines.contains($0) }
    }

    /// The currency the shown figures are in: the default currency at the last load.
    public private(set) var defaultCurrencyCode: String

    /// The previous period of the same length, e.g. "September", "2025" or "20.10.2026 – 26.10.2026";
    /// `nil` for All time, which has nothing to compare with.
    public var previousPeriodTitle: String? {
        // The formatter and the calendar aren't observable: reading this redraws the title when they change.
        _ = formatRevision
        let appDateFormatter = deps.appDateFormatter
        let calendar = deps.appCalendar.calendar
        let previous = selectedPeriod.shifted(by: -1, calendar: calendar)
        switch previous {
        case let .day(date):
            return appDateFormatter.string(fromDay: date)
        case .week, .custom:
            let (start, end) = previous.dateRange(calendar: calendar)
            return periodFormatter.range(from: start, to: end, calendar: calendar)
        case let .month(month, year):
            return Self.monthTitle(month: month, year: year, includesYear: year != selectedYear)
        case let .year(year):
            return String(year)
        case .allTime:
            return nil
        }
    }

    @ObservationIgnored public lazy var dateSwitcherViewModel: DateSwitcherViewModel = {
        let appCalendar = deps.appCalendar
        let vm = DateSwitcherViewModel(
            selectedPeriod: selectedPeriod,
            periodFormatter: periodFormatter,
            calendar: PeriodCalendar(current: { appCalendar.calendar }, changes: appCalendar.calendarDidChange),
            availablePeriods: Constants.availablePeriods,
            now: now
        )
        setupDateSwitcherSubscription(vm)
        return vm
    }()

    // MARK: - Constructors

    public init(
        deps: Deps,
        parentCategoryId: String?,
        initialSelectedPeriod: SelectedPeriod? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        self.deps = deps
        self.parentCategoryId = parentCategoryId
        self.selectedPeriod = initialSelectedPeriod ?? .containing(now(), kind: .month)
        self.now = now
        self.defaultCurrencyCode = deps.userDefaultsStorage.defaultCurrencyId
        let storedMode: String? = deps.userDefaultsStorage.value(forKey: Constants.chartModeKey)
        self.chartMode = storedMode.flatMap(OverviewChartMode.init(rawValue:)) ?? .donut
    }

    // MARK: - Public Methods

    /// Loads the period, then reloads it when the data, the default currency or the calendar changes, until the
    /// calling task is cancelled.
    ///
    /// The screen calls it from `.task`, so returning from Transactions loads again. A sheet over the screen (a new
    /// transaction, Settings) doesn't restart `.task`; the streams bring its changes.
    public func observe() async {
        let debouncer = Debouncer(delay: Constants.reloadDebounce) { [weak self] in
            guard let self else { return }
            Task { await self.refresh() }
        }
        // Registered before the load reads the currency, so a change in between isn't missed.
        let defaultsChanges = NotificationCenter.default.events(named: UserDefaults.didChangeNotification)
        async let data: Void = observeDataChanges(debouncer)
        async let currency: Void = observeDefaultCurrency(defaultsChanges, debouncer)
        async let calendar: Void = observeCalendar(debouncer)
        async let dateFormat: Void = observeDateFormat()
        await refresh()
        _ = await (data, currency, calendar, dateFormat)
        debouncer.cancel()
    }

    /// Loads the period again.
    func refresh() async {
        await loadData()
    }

    public func selectType(_ type: CategoryType) async {
        guard type != selectedType else { return }
        selectedType = type
        await loadData()
    }

    /// Switches between the donut and the line chart and remembers the choice.
    public func toggleChartMode() async {
        chartMode = chartMode == .donut ? .line : .donut
        deps.userDefaultsStorage.set(chartMode.rawValue, forKey: Constants.chartModeKey)
        hasLoaded = false
        await loadData()
    }

    /// Shows or hides a line; the chart rescales to the lines that remain.
    public func toggleTrendLine(_ line: TrendLine) {
        if hiddenTrendLines.contains(line) {
            hiddenTrendLines.remove(line)
        } else {
            hiddenTrendLines.insert(line)
        }
    }

    /// Selects the slice, or clears the selection when it is already selected.
    func selectSlice(id: String) {
        selectedSliceId = selectedSliceId == id ? nil : id
        Logger.shared.debug("\(Self.self).\(#function). selectedSliceId: \(selectedSliceId ?? "nil")")
    }

    /// What the donut center and VoiceOver call a slice: the category, "No subcategory" for a
    /// drill-down's parent-own row, or "Other".
    func name(of slice: CategoryBreakdown.Slice) -> String {
        guard case .category = slice.kind, let row = breakdown.sliceRows(slice).first else {
            return Strings.Overview.other
        }
        return row.spending.isParentOwn ? Strings.Overview.noSubcategory : row.spending.category.name
    }

    /// `true` when tapping the row should show the category's subcategories rather than its
    /// transactions.
    public func drillsDown(into category: SpendingCategory) -> Bool {
        drillDownCategoryIds.contains(category.id)
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let parentCategoryId: String?
    private let now: () -> Date
    /// Counts changes of the date format and the calendar.
    private var formatRevision = 0
    /// The latest load. A new load cancels it, so an older, slower load can't overwrite newer data.
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    private var selectedYear: Int? {
        switch selectedPeriod {
        case let .month(_, year), let .year(year): year
        case let .day(date), let .week(date), let .custom(date, _): deps.appCalendar.calendar.component(.year, from: date)
        case .allTime: nil
        }
    }

    private var periodFormatter: DatePeriodFormatter {
        let appDateFormatter = deps.appDateFormatter
        return DatePeriodFormatter(
            day: appDateFormatter.string(fromDay:),
            month: appDateFormatter.string(fromMonth:year:),
            changes: appDateFormatter.formatDidChange
        )
    }

    // MARK: - Constants

    private enum Constants {
        static let reloadDebounce: Duration = .milliseconds(300)
        static let chartModeKey = "overview.chartMode"
        /// Penpot "Overview" period menu: no Day, a divider before Custom.
        static let availablePeriods: [DatePeriod] = [.week, .month, .year, .custom, .allTime]
        static let monthTemplate = "LLLL"
        static let monthYearTemplate = "LLLLyyyy"
    }
}

// MARK: - Private Methods

private extension OverviewViewModel {
    /// Transactions, categories, currencies and rates, accounts. A load reads the categories, which sends them
    /// again unchanged; `forEachChange` drops equal repeats, so a load doesn't start the next one.
    func observeDataChanges(_ debouncer: Debouncer) async {
        // TODO(KEEP-134): read transactions themselves once the use case returns a stream.
        // TODO(KEEP-136): same for categories.
        let transactions = deps.observeTransactionsUseCase.execute().updates()
        let categories = deps.observeCategoriesUseCase.execute().updates()
        let currencies = deps.observeCurrenciesUseCase.execute()
        let accounts = deps.observeAccountsUseCase.execute()
        async let transactionChanges: Void = transactions.forEachChange { debouncer.trigger() }
        async let categoryChanges: Void = categories.forEachChange { debouncer.trigger() }
        async let currencyChanges: Void = currencies.forEachChange { debouncer.trigger() }
        async let accountChanges: Void = accounts.forEachChange { debouncer.trigger() }
        _ = await (transactionChanges, categoryChanges, currencyChanges, accountChanges)
    }

    func observeDefaultCurrency(_ defaultsChanges: AsyncStream<Void>, _ debouncer: Debouncer) async {
        for await _ in defaultsChanges where deps.userDefaultsStorage.defaultCurrencyId != defaultCurrencyCode {
            debouncer.trigger()
        }
    }

    /// The first day of the week moves the line chart's week buckets and the previous week's title.
    func observeCalendar(_ debouncer: Debouncer) async {
        // TODO(KEEP-136): read the stream itself once the calendar has one.
        for await _ in deps.appCalendar.calendarDidChange.updates() {
            formatRevision += 1
            debouncer.trigger()
        }
    }

    /// The date format only changes titles, so nothing reloads.
    func observeDateFormat() async {
        // TODO(KEEP-136): read the stream itself once the formatter has one.
        for await _ in deps.appDateFormatter.formatDidChange.updates() {
            formatRevision += 1
        }
    }

    func setupDateSwitcherSubscription(_ vm: DateSwitcherViewModel) {
        vm.onPeriodChange = { [weak self] newPeriod in
            guard let self, self.selectedPeriod != newPeriod else { return }
            self.selectedPeriod = newPeriod
            Logger.shared.debug("\(Self.self).\(#function). selectedPeriod: \(selectedPeriod)")
            Task {
                await self.loadData()
            }
        }
    }

    /// Every load goes through here: it cancels the previous one and waits for the new one.
    func loadData() async {
        loadTask?.cancel()
        let task = Task { await performLoad() }
        loadTask = task
        await task.value
    }

    func performLoad() async {
        Logger.shared.debug("\(Self.self).\(#function)")
        isLoading = true
        error = nil
        selectedSliceId = nil
        let currencyCode = deps.userDefaultsStorage.defaultCurrencyId

        do {
            let accounts = try await deps.getAccountsUseCase.execute()
            let converter = CurrencyConverter(
                defaultCurrencyCode: currencyCode,
                currencies: try await deps.getCurrenciesUseCase.execute(),
                accounts: accounts
            )
            let allTimeBounds = selectedPeriod == .allTime
                ? try await deps.getTransactionDateBoundsUseCase.execute(predicates: [.isDraft(false)])
                : nil
            try Task.checkCancellation()
            if selectedPeriod == .allTime {
                dateSwitcherViewModel.allTimeBounds = allTimeBounds
            }
            if showsLineChart {
                let loaded = try await loadTrends(converter: converter, accounts: accounts, allTimeBounds: allTimeBounds)
                try Task.checkCancellation()
                defaultCurrencyCode = currencyCode
                trends = loaded
            } else {
                let loaded = try await loadBreakdown(converter: converter)
                try Task.checkCancellation()
                defaultCurrencyCode = currencyCode
                breakdown = loaded.breakdown
                drillDownCategoryIds = loaded.drillDownCategoryIds
                parentSubtreeCategoryIds = loaded.parentSubtreeCategoryIds
            }
            hasLoaded = true
        } catch {
            // A cancelled load was replaced by a newer one, which owns the state and the spinner.
            guard !Task.isCancelled, !(error is CancellationError) else {
                Logger.shared.info("[OverviewViewModel] Load cancelled: \(error)")
                return
            }
            Logger.shared.error("[OverviewViewModel] Can't load the overview: \(error)")
            self.error = error.localizedDescription
            defaultCurrencyCode = currencyCode
            breakdown = .empty
            trends = .empty
            if selectedPeriod == .allTime {
                // Bounds from an earlier load would title data that isn't shown; the title reads "All time".
                dateSwitcherViewModel.allTimeBounds = nil
            }
        }

        isLoading = false
    }

    /// A breakdown together with what the screen needs to route taps on its rows.
    struct LoadedBreakdown {
        let breakdown: CategoryBreakdown
        let drillDownCategoryIds: Set<String>
        let parentSubtreeCategoryIds: Set<String>
    }

    func loadBreakdown(converter: CurrencyConverter) async throws -> LoadedBreakdown {
        let categories = try await displayedCategories()
        let allCategories = try await deps.getCategoriesUseCase.execute()
        // All time spans distantPast…distantFuture, so the filter keeps every transaction.
        let (startDate, endDate) = selectedPeriod.dateRange(calendar: deps.appCalendar.calendar)
        // A split's parts count on their own, each under its category.
        let totals = try await deps.getCategoryTotalsUseCase.execute(predicates: [
            .dateInRange(from: startDate, to: endDate),
            .transactionType(selectedType == .expense ? .expense : .income)
        ])
        let tree = CategoryAmountTree(
            categories: allCategories,
            ownAmounts: amountsByCategory(totals, converter: converter)
        )

        var rows = categories.map { CategorySpending(category: $0, amount: Amount(tree.subtreeAmount(of: $0.id))) }
        var subtreeIds: Set<String> = []
        if let parentCategoryId, let parent = allCategories.first(where: { $0.id == parentCategoryId }) {
            rows.append(CategorySpending(category: parent, amount: Amount(tree.ownAmount(of: parentCategoryId)), isParentOwn: true))
            subtreeIds = tree.subtreeIds(of: parentCategoryId)
        }

        let spendings = selectedType == .expense
            ? rows.filter { $0.amount < 0 }.sorted { $0.amount < $1.amount }
            : rows.filter { $0.amount > 0 }.sorted { $0.amount > $1.amount }
        return LoadedBreakdown(
            breakdown: CategoryBreakdown(spendings: spendings),
            drillDownCategoryIds: Set(categories.map(\.id).filter { tree.descendantsAmount(of: $0) != 0 }),
            parentSubtreeCategoryIds: subtreeIds
        )
    }

    /// Top-level categories on the root screen, the parent's subcategories on a drill-down.
    func displayedCategories() async throws -> [SpendingCategory] {
        let categories: [SpendingCategory]
        if let parentCategoryId {
            categories = try await deps.getSubcategoriesUseCase.execute(parentId: parentCategoryId)
        } else {
            categories = try await deps.getTopLevelCategoriesUseCase.execute()
        }
        return categories.filter { $0.type == selectedType }
    }

    /// Signed amounts per category (any level) from the store's per-account totals, each converted by
    /// its account. Converted amounts are summed as exact decimals and rounded once per category.
    func amountsByCategory(_ totals: [CategoryTotals], converter: CurrencyConverter) -> [String: Decimal] {
        var amounts: [String: Decimal] = [:]
        for total in totals {
            guard let categoryId = total.categoryId else { continue }
            switch selectedType {
            case .expense:
                amounts[categoryId, default: 0] -= converter.toDefault(total.expense, accountId: total.accountId)
            case .income:
                amounts[categoryId, default: 0] += converter.toDefault(total.income, accountId: total.accountId)
            }
        }
        return amounts
    }

    /// The line chart: flows and balances read from the store per bucket (a few dozen small queries).
    ///
    /// All time without transactions has nothing to chart.
    func loadTrends(
        converter: CurrencyConverter,
        accounts: [Account],
        allTimeBounds: DateInterval?
    ) async throws -> TrendsData {
        guard let query = TrendsQuery(
            period: selectedPeriod,
            now: now(),
            allTimeBounds: allTimeBounds,
            calendar: deps.appCalendar.calendar
        ) else { return .empty }
        let includedAccounts = accounts.filter(\.isIncludedInTotal)
        var bucketFlows: [FlowTotals] = []
        var bucketBalances: [Decimal] = []
        for bucket in query.shownBuckets {
            try Task.checkCancellation()
            bucketFlows.append(try await flows(from: bucket.start, to: bucket.end, converter: converter))
            bucketBalances.append(try await totalBalance(at: bucket.balanceDate, of: includedAccounts, converter: converter))
        }
        let amounts = TrendsAmounts(
            bucketFlows: bucketFlows,
            bucketBalances: bucketBalances,
            periodFlows: try await flows(from: query.start, to: query.end, converter: converter),
            closingBalance: try await totalBalance(at: query.closingBalanceDate, of: includedAccounts, converter: converter),
            previous: try await previousAmounts(of: query, accounts: includedAccounts, converter: converter)
        )
        return TrendsData(query: query, amounts: amounts)
    }

    /// The previous period's flows and closing balance; `nil` when there is none (All time).
    func previousAmounts(
        of query: TrendsQuery,
        accounts: [Account],
        converter: CurrencyConverter
    ) async throws -> TrendsAmounts.Previous? {
        guard let previous = query.previous else { return nil }
        return TrendsAmounts.Previous(
            flows: try await flows(from: previous.start, to: previous.end, converter: converter),
            closingBalance: try await totalBalance(at: previous.closingBalanceDate, of: accounts, converter: converter)
        )
    }

    /// Income and expense from `start` to `end` by the donut's rules: group parents are skipped, their
    /// parts count. Each account's totals are converted by its currency.
    func flows(
        from start: Date,
        to end: Date,
        converter: CurrencyConverter
    ) async throws -> FlowTotals {
        let totals = try await deps.getCategoryTotalsUseCase.execute(predicates: [
            .dateInRange(from: start, to: end),
            .transactionTypes([.income, .expense])
        ])
        return FlowTotals(
            income: totals.map { converter.toDefault($0.income, accountId: $0.accountId) }.reduce(0, +),
            expense: totals.map { converter.toDefault($0.expense, accountId: $0.accountId) }.reduce(0, +)
        )
    }

    /// The total balance of `accounts` at `date`.
    ///
    /// Each one's initial balance plus its transactions up to then, by the account balance rules (the
    /// store's), converted to the default currency.
    func totalBalance(
        at date: Date,
        of accounts: [Account],
        converter: CurrencyConverter
    ) async throws -> Decimal {
        let balances = try await deps.getAccountBalancesUseCase.execute(asOf: date)
        return accounts
            .map { account in
                // Absent: no transactions up to `date`, so only the initial balance.
                let transactionsBalance = balances[account.id] ?? .zero
                return converter.toDefault(account.initialBalance + transactionsBalance, currencyCode: account.currencyCode)
            }
            .reduce(0, +)
    }

    static func monthTitle(
        month: Int,
        year: Int,
        includesYear: Bool
    ) -> String {
        let date = Calendar.current.date(from: DateComponents(year: year, month: month)) ?? Date()
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate(includesYear ? Constants.monthYearTemplate : Constants.monthTemplate)
        return formatter.string(from: date)
    }
}
