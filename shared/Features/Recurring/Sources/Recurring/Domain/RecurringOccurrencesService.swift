import CoreUtilities
import Foundation
import RecurringApi
import StorageApi

@MainActor
public protocol RecurringOccurrencesServiceDeps {
    var generateRecurringOccurrencesUseCase: GenerateRecurringOccurrencesUseCase { get }
    var notificationCenter: NotificationCenter { get }
    /// What each merge changed, after the local store applied it, from the call on.
    func storeChanges() -> AsyncStream<DocumentChanges>
    /// A value each time the app returns to the foreground, from the call on.
    func willEnterForeground() -> AsyncStream<Void>
    /// Returns once the local store has been filled from the document after launch.
    ///
    /// Or once the document is unavailable (private drafts still generate; shared writes are refused and the
    /// run reports `skippedSharedRules`). Returns early when the calling task is cancelled.
    func waitUntilStoreIsReady() async
}

/// Runs the occurrence generator at launch and whenever occurrences may have fallen due.
///
/// Started from `AppLaunchTasks.run()`.
@MainActor
public final class RecurringOccurrencesService: RecurringOccurrencesRunning {
    public typealias Deps = RecurringOccurrencesServiceDeps

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    deinit {
        readers.forEach { $0.cancel() }
    }

    // MARK: - Public Methods

    public func runCompletions() -> AsyncStream<RecurringOccurrencesReport> {
        completions.events()
    }

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        readers = [
            requestRun(after: deps.notificationCenter.events(named: .NSCalendarDayChanged)),
            requestRun(after: deps.willEnterForeground()),
            requestRun(after: deps.storeChanges()) { $0.touches([.recurringRule, .transaction]) }
        ]
        requestRun()
    }

    @discardableResult
    public func runNow() async -> RecurringOccurrencesReport {
        await deps.waitUntilStoreIsReady()
        guard !Task.isCancelled else {
            // The caller gave up (a newer notification tap): no run, nothing to report to others.
            Logger.shared.info("\(Constants.logTag) runNow() cancelled while waiting for the store")
            return RecurringOccurrencesReport(wasCancelled: true)
        }
        let report = await deps.generateRecurringOccurrencesUseCase.execute()
        completions.send(report)
        return report
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let completions = EventBroadcast<RecurringOccurrencesReport>()
    private var readers: [Task<Void, Never>] = []
    private var isStarted = false
    /// A trigger arrived that the current (or next) run hasn't covered yet.
    private var needsRun = false
    private var loop: Task<Void, Never>?

    // MARK: - Constants

    private enum Constants {
        static let logTag = "[RecurringOccurrences]"
    }
}

// MARK: - Private Methods

private extension RecurringOccurrencesService {
    /// Reads `triggers` and requests a run for each that `isRelevant`.
    func requestRun<Trigger: Sendable>(
        after triggers: AsyncStream<Trigger>,
        where isRelevant: @escaping (Trigger) -> Bool = { _ in true }
    ) -> Task<Void, Never> {
        Task { [weak self] in
            for await trigger in triggers where isRelevant(trigger) {
                self?.requestRun()
            }
        }
    }

    /// Coalesces triggers into one loop.
    ///
    /// One loop runs while triggers keep arriving, so a burst during a run (several merges, foreground and day
    /// change together) makes one more run, not one each.
    func requestRun() {
        needsRun = true
        guard loop == nil else { return }
        loop = Task { [weak self] in
            await self?.runWhileNeeded()
        }
    }

    func runWhileNeeded() async {
        await deps.waitUntilStoreIsReady()
        while needsRun, !Task.isCancelled {
            needsRun = false
            let report = await deps.generateRecurringOccurrencesUseCase.execute()
            completions.send(report)
        }
        loop = nil
    }
}
