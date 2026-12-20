import AccountsApi
import Analytics
import BudgetsApi
import CategoriesApi
import Combine
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import FactoryKit
import Foundation
import TransactionsApi

/// What the Budget tab reads.
@MainActor
public protocol BudgetViewModelDeps {
    var observeBudgetPlanUseCase: ObserveBudgetPlanUseCase { get }
    var getBudgetMonthSummaryUseCase: GetBudgetMonthSummaryUseCase { get }
    var observeTransactionsUseCase: ObserveTransactionsUseCase { get }
    var observeCategoriesUseCase: ObserveCategoriesUseCase { get }
    var observeCurrenciesUseCase: ObserveCurrenciesUseCase { get }
    var observeAccountsUseCase: ObserveAccountsUseCase { get }
    var analytics: any AnalyticsService { get }
}

/// The Budget tab: one month against the plan (or the month's results without one).
@MainActor
final class BudgetViewModel: ObservableObject {
    typealias Deps = BudgetViewModelDeps

    // MARK: - Public Variables

    /// Nil until the first load finishes.
    @Published private(set) var state: BudgetTabViewState?
    @Published private(set) var selectedPeriod: SelectedPeriod

    var hasPlan: Bool { !plan.isEmpty }

    lazy var dateSwitcherViewModel: DateSwitcherViewModel = {
        let viewModel = DateSwitcherViewModel(
            selectedPeriod: selectedPeriod,
            periodFormatter: DatePeriodFormatter(
                day: appDateFormatter.string(fromDay:),
                month: appDateFormatter.string(fromMonth:year:),
                changes: appDateFormatter.formatDidChange
            ),
            availablePeriods: [.month]
        )
        viewModel.$selectedPeriod
            .dropFirst()
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] period in
                self?.selectedPeriod = period
                self?.reload()
            }
            .store(in: &cancellables)
        return viewModel
    }()

    // MARK: - Constructors

    init(
        deps: Deps,
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .autoupdatingCurrent
    ) {
        self.deps = deps
        self.calendar = calendar
        self.selectedPeriod = .containing(now(), kind: .month)
    }

    // MARK: - Public Methods

    /// Subscribes to the plan and to the data the month is computed from (transactions, categories,
    /// currencies and rates, accounts); each change reloads the month. Called again when the tab
    /// reappears, it reloads (as Overview does), which also picks up a changed default currency.
    func start() {
        // Not `cancellables.isEmpty`: the body reads `dateSwitcherViewModel` first, and its lazy
        // init stores a subscription there.
        guard !isStarted else {
            reload()
            return
        }
        isStarted = true
        _ = dateSwitcherViewModel
        deps.observeBudgetPlanUseCase.execute()
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] lines in
                self?.plan = lines
                self?.reload()
            }
            .store(in: &cancellables)
        deps.monthDataChanges()
            .sink { [weak self] in self?.reload() }
            .store(in: &cancellables)
    }

    /// Reloads the selected month; a newer call cancels an older one.
    func reload() {
        loadTask?.cancel()
        let period = selectedPeriod
        let plan = plan
        loadTask = Task { [weak self] in
            await self?.load(period: period, plan: plan)
        }
    }

    /// Awaits the current load (tests, pull to refresh).
    func waitForLoad() async {
        await loadTask?.value
    }

    // MARK: - Private Variables

    @Injected(\.appDateFormatter)
    private var appDateFormatter: AppDateFormatter

    private let deps: Deps
    private let calendar: Calendar
    private var plan: [BudgetLine] = []
    private var isStarted = false
    private var loadTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []
}

// MARK: - Private Methods

private extension BudgetViewModel {
    func load(
        period: SelectedPeriod,
        plan: [BudgetLine]
    ) async {
        let (month, _) = period.dateRange()
        let previousMonth = calendar.date(byAdding: .month, value: -1, to: month) ?? month
        do {
            let summary = try await deps.getBudgetMonthSummaryUseCase.execute(month: month, plan: plan)
            // Without a plan the tab compares the month with the previous one.
            let previous = plan.isEmpty
                ? try await deps.getBudgetMonthSummaryUseCase.execute(month: previousMonth, plan: [])
                : nil
            try Task.checkCancellation()
            state = BudgetTabViewStateBuilder(
                summary: summary,
                previous: previous,
                monthName: monthName(month),
                previousMonthName: monthName(previousMonth)
            ) { BudgetMoneyFormatter.format($0, currencyCode: summary.currencyCode) }
            .build()
        } catch is CancellationError {
            // A newer load (month switch, plan change) replaced this one; it keeps the shown data.
            Logger.shared.info("Budget: load cancelled")
        } catch {
            // No new error UI (plan "Failure paths"): the tab keeps the last loaded month.
            Logger.shared.error("Budget: failed to load the month: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .budgetLine, operation: .read)
        }
    }

    /// "November": the standalone month name.
    func monthName(_ date: Date) -> String {
        date.formatted(.dateTime.month(.wide))
    }
}
