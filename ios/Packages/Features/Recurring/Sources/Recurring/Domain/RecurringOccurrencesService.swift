import Combine
import CoreUtilities
import Foundation
import RecurringApi

@MainActor
public protocol RecurringOccurrencesServiceDeps {
    var generateRecurringOccurrencesUseCase: GenerateRecurringOccurrencesUseCase { get }
    /// Emits after the local store applied a merge that touched recurring rules or transactions.
    var relevantStoreChangesPublisher: AnyPublisher<Void, Never> { get }
    /// Emits when the app returns to the foreground.
    var willEnterForegroundPublisher: AnyPublisher<Void, Never> { get }
    var notificationCenter: NotificationCenter { get }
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

    // MARK: - Public Variables

    public var runCompletedPublisher: AnyPublisher<RecurringOccurrencesReport, Never> {
        runCompletedSubject.eraseToAnyPublisher()
    }

    // MARK: - Constructors

    public init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    public func start() {
        guard !isStarted else { return }
        isStarted = true
        deps.notificationCenter.publisher(for: .NSCalendarDayChanged)
        .map { _ in () }
        .merge(with: deps.willEnterForegroundPublisher, deps.relevantStoreChangesPublisher)
        .receive(on: DispatchQueue.main)
        .sink { [weak self] in self?.requestRun() }
        .store(in: &cancellables)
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
        runCompletedSubject.send(report)
        return report
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let runCompletedSubject = PassthroughSubject<RecurringOccurrencesReport, Never>()
    private var cancellables: Set<AnyCancellable> = []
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
            runCompletedSubject.send(report)
        }
        loop = nil
    }
}
