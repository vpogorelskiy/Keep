import Analytics
import BudgetsApi
import Combine
import CoreDomain
import CoreUtilities
import Foundation

/// Home's This month card: the current month against the plan, or the month's results
/// without one. It reads the same data as the Budget tab (`BudgetViewModelDeps`) and reloads on the
/// same changes.
@MainActor
final class BudgetMonthCardViewModel: ObservableObject {
    typealias Deps = BudgetViewModelDeps

    // MARK: - Public Variables

    /// Nil until the first load finishes: Home hides the section until then. A failed reload keeps
    /// the last loaded month.
    @Published private(set) var state: HomeMonthCardState?

    // MARK: - Constructors

    init(
        deps: Deps,
        now: @escaping () -> Date = Date.init
    ) {
        self.deps = deps
        self.now = now
    }

    // MARK: - Public Methods

    /// Subscribes to the plan and to the data the month is computed from; each change reloads. Called
    /// again when Home reappears, it reloads, which also picks up a new month or default currency.
    func start() {
        guard !isStarted else {
            reload()
            return
        }
        isStarted = true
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
    private var plan: [BudgetLine] = []
    private var isStarted = false
    private var loadTask: Task<Void, Never>?
    private var cancellables: Set<AnyCancellable> = []
}

// MARK: - Private Methods

private extension BudgetMonthCardViewModel {
    func load(plan: [BudgetLine]) async {
        let month = now()
        do {
            let summary = try await deps.getBudgetMonthSummaryUseCase.execute(month: month, plan: plan)
            try Task.checkCancellation()
            let newState = HomeMonthCardStateBuilder(
                summary: summary,
                monthName: month.formatted(.dateTime.month(.wide))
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
