#if canImport(SkipFuse)
import SkipFuse
#endif
import Analytics
import BudgetsApi
import CoreDomain
import CoreUtilities
import Foundation
import Observation

/// Home's This month card: the current month against the plan, or the month's results
/// without one. It reads the same data as the Budget tab (`BudgetViewModelDeps`) and reloads on the
/// same changes.
@MainActor
@Observable
final class BudgetMonthCardViewModel {
    typealias Deps = BudgetViewModelDeps

    // MARK: - Public Variables

    /// Nil until the first load finishes: Home hides the section until then. A failed reload keeps
    /// the last loaded month.
    private(set) var state: HomeMonthCardState?

    // MARK: - Constructors

    init(
        deps: Deps,
        now: @escaping () -> Date = Date.init
    ) {
        self.deps = deps
        self.now = now
    }

    // MARK: - Public Methods

    /// Follows the plan and the data the month is computed from until the calling task is cancelled; each
    /// change reloads. When Home reappears, the section calls it again and the month
    /// reloads, which also picks up a new month or default currency.
    func observe() async {
        async let dataChanges: Void = deps.observeMonthDataChanges { [weak self] in self?.reload() }
        await observePlan()
        await dataChanges
    }

    /// Reloads the current month; a newer call cancels an older one.
    func reload() {
        loadTask?.cancel()
        let plan = plan
        loadTask = Task { [weak self] in
            await self?.load(plan: plan)
        }
    }

    /// Awaits the current load (tests).
    func waitForLoad() async {
        await loadTask?.value
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let now: () -> Date
    @ObservationIgnored private var plan: [BudgetLine] = []
    @ObservationIgnored private var loadTask: Task<Void, Never>?
}

// MARK: - Private Methods

private extension BudgetMonthCardViewModel {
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

    func load(plan: [BudgetLine]) async {
        let month = now()
        do {
            let summary = try await deps.getBudgetMonthSummaryUseCase.execute(month: month, plan: plan)
            try Task.checkCancellation()
            let newState = HomeMonthCardStateBuilder(
                summary: summary,
                monthName: month.formatted(.dateTime.month(.wide).locale(.app))
            ) { BudgetMoneyFormatter.format($0, currencyCode: summary.currencyCode) }
            .build()
            // Only a real change re-renders Home: reloads are frequent and usually equal.
            if newState != state {
                state = newState
            }
        } catch is CancellationError {
            // A newer load (plan or data change, Home reappearing) replaced this one; it keeps the shown data.
            Logger.shared.info("Home This month: load cancelled")
        } catch {
            // No error UI (plan "Failure paths"): the card keeps the last month, or stays hidden.
            Logger.shared.error("Home This month: failed to load the month: \(error)")
            deps.analytics.trackError(layer: .presentation, error: error, entityType: .budgetLine, operation: .read)
        }
    }
}
