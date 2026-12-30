#if canImport(SkipFuse)
import SkipFuse
#endif
import AccountsApi
import Analytics
import BudgetsApi
import CategoriesApi
import CoreDomain
import CoreUI
import CoreUtilities
import CurrenciesApi
import Foundation
import Observation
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
    var appDateFormatter: AppDateFormatter { get }
    var analytics: any AnalyticsService { get }
}

/// The Budget tab: one month against the plan (or the month's results without one).
@MainActor
@Observable
final class BudgetViewModel {
    typealias Deps = BudgetViewModelDeps

    // MARK: - Public Variables

    /// Nil until the first load finishes.
    private(set) var state: BudgetTabViewState?
    private(set) var selectedPeriod: SelectedPeriod

    var hasPlan: Bool { !plan.isEmpty }

    @ObservationIgnored lazy var dateSwitcherViewModel: DateSwitcherViewModel = {
        let appDateFormatter = deps.appDateFormatter
        let viewModel = DateSwitcherViewModel(
            selectedPeriod: selectedPeriod,
            periodFormatter: DatePeriodFormatter(
                day: appDateFormatter.string(fromDay:),
                month: appDateFormatter.string(fromMonth:year:)
            ),
            availablePeriods: [.month]
        )
        viewModel.onPeriodChange = { [weak self] period in
            guard let self, self.selectedPeriod != period else { return }
            self.selectedPeriod = period
            self.reload()
        }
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

    /// Follows the plan and the data the month is computed from until the calling task is cancelled; each
    /// change reloads. When the tab reappears, the screen calls it again and the month
    /// reloads, which also picks up a changed default currency.
    func observe() async {
        async let dataChanges: Void = deps.observeMonthDataChanges { [weak self] in self?.reload() }
        await observePlan()
        await dataChanges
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

    private let deps: Deps
    private let calendar: Calendar
    private var plan: [BudgetLine] = []
    @ObservationIgnored private var loadTask: Task<Void, Never>?
}

// MARK: - Private Methods

private extension BudgetViewModel {
    /// The first plan always loads the month; later ones only when they differ.
    func observePlan() async {
        var hasLoadedPlan = false
        for await lines in deps.observeBudgetPlanUseCase.execute() {
            guard !hasLoadedPlan || lines != plan else { continue }
            hasLoadedPlan = true
            plan = lines
            reload()
        }
    }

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
        date.formatted(.dateTime.month(.wide).locale(.app))
    }
}
