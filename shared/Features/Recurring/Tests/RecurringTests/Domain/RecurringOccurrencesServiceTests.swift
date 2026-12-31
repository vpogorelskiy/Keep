import CoreDomain
import CoreUtilities
import Foundation
import RecurringApi
import StorageApi
import TestSupport
import XCTest
@testable import Recurring

/// When the generator runs: launch, foreground, day change, merges; bursts coalesce.
@MainActor
final class RecurringOccurrencesServiceTests: XCTestCase {
    private var deps: ServiceDeps!
    private var sut: RecurringOccurrencesService!

    override func setUp() async throws {
        try await super.setUp()
        deps = ServiceDeps()
        sut = RecurringOccurrencesService(deps: deps)
    }

    func testStart_runsOnceTheStoreIsReady() async {
        deps.generator.isStoreReady = false
        sut.start()
        // Nothing to wait for: the run must not start before the store is ready.
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(deps.generator.runCount, 0)

        deps.generator.markStoreReady()

        await waitUntil { self.deps.generator.runCount == 1 }
    }

    func testRunNow_cancelledWhileWaitingForTheStore_returnsWithoutRunning() async {
        deps.generator.isStoreReady = false
        let sut: RecurringOccurrencesService = sut
        let run = Task { await sut.runNow() }
        await waitUntil { self.deps.generator.waiterCount == 1 }

        run.cancel()
        let report = await run.value

        XCTAssertTrue(report.wasCancelled)
        XCTAssertEqual(deps.generator.runCount, 0)
    }

    func testForegroundDayChangeAndMerges_triggerRuns() async {
        sut.start()
        await waitUntil { self.deps.generator.runCount == 1 }

        deps.foreground.send(())
        await waitUntil { self.deps.generator.runCount == 2 }
        deps.center.post(name: .NSCalendarDayChanged, object: nil)
        await waitUntil { self.deps.generator.runCount == 3 }
        deps.changes.send(.all)
        await waitUntil { self.deps.generator.runCount == 4 }
    }

    func testMergeOfOtherEntities_doesNotRun() async {
        sut.start()
        await waitUntil { self.deps.generator.runCount == 1 }

        deps.changes.send(.entities([.spendingCategory: ["c1"]]))
        // Nothing to wait for: give a wrong run the time to happen.
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(deps.generator.runCount, 1)

        deps.changes.send(.entities([.recurringRule: ["r1"]]))
        await waitUntil { self.deps.generator.runCount == 2 }
    }

    #if !os(Android)
    func testStart_observesDayChangesBeforeItReturns() {
        sut.start()

        // A day change posted before the reader's task first runs would otherwise be missed.
        XCTAssertEqual(deps.center.observedNames, [.NSCalendarDayChanged])
    }
    #endif

    func testDayChangeDuringARun_makesOneMoreRun() async {
        deps.generator.holdsRuns = true
        sut.start()
        await waitUntil { self.deps.generator.runCount == 1 }

        deps.center.post(name: .NSCalendarDayChanged, object: nil)
        // Let the reader take the trigger while the first run is held.
        try? await Task.sleep(nanoseconds: 50_000_000)
        deps.generator.holdsRuns = false
        deps.generator.releaseHeldRun()

        await waitUntil { self.deps.generator.runCount == 2 }
    }

    func testBurstDuringARun_coalescesIntoOneMoreRun() async {
        deps.generator.holdsRuns = true
        sut.start()
        await waitUntil { self.deps.generator.runCount == 1 }

        for _ in 0..<5 { deps.changes.send(.all) }
        deps.foreground.send(())
        // Let the readers take the triggers while the first run is held.
        try? await Task.sleep(nanoseconds: 50_000_000)
        deps.generator.holdsRuns = false
        deps.generator.releaseHeldRun()

        await waitUntil { self.deps.generator.runCount == 2 }
        // Nothing to wait for: no third run may follow.
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(deps.generator.runCount, 2)
    }

    func testEveryRun_publishesItsReport() async {
        let reports = StreamRecorder(sut.runCompletions())
        deps.generator.report = RecurringOccurrencesReport(draftsCreated: ["d1"])

        sut.start()
        await waitUntil { reports.values.count == 1 }
        let report = await sut.runNow()

        XCTAssertEqual(report.draftsCreated, ["d1"])
        await waitUntil { reports.values.count == 2 }
        reports.stop()
    }

    func testStartTwice_subscribesOnce() async {
        sut.start()
        sut.start()
        await waitUntil { self.deps.generator.runCount == 1 }

        deps.changes.send(.all)

        await waitUntil { self.deps.generator.runCount == 2 }
        // Nothing to wait for: a second subscription would add a third run.
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(deps.generator.runCount, 2)
    }
}

// MARK: - Fakes

@MainActor
private final class CountingGenerator: GenerateRecurringOccurrencesUseCase {
    private(set) var runCount = 0
    var report = RecurringOccurrencesReport()
    var holdsRuns = false
    var isStoreReady = true
    private var heldRun: CheckedContinuation<Void, Never>?
    private var storeReadyWaiters: [UUID: CheckedContinuation<Void, Never>] = [:]

    var waiterCount: Int { storeReadyWaiters.count }

    func execute() async -> RecurringOccurrencesReport {
        runCount += 1
        if holdsRuns {
            await withCheckedContinuation { heldRun = $0 }
        }
        return report
    }

    func releaseHeldRun() {
        heldRun?.resume()
        heldRun = nil
    }

    /// Like the real wait: returns once the store is ready, or when the task is cancelled.
    func waitUntilStoreIsReady() async {
        guard !isStoreReady else { return }
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { storeReadyWaiters[id] = $0 }
        } onCancel: {
            Task { @MainActor in self.resumeWaiter(id) }
        }
    }

    func markStoreReady() {
        isStoreReady = true
        storeReadyWaiters.values.forEach { $0.resume() }
        storeReadyWaiters = [:]
    }

    func resumeWaiter(_ id: UUID) {
        storeReadyWaiters.removeValue(forKey: id)?.resume()
    }
}

#if !os(Android)
/// Records the names it is asked to observe. Android's Foundation doesn't let `addObserver` be overridden.
private final class RecordingNotificationCenter: NotificationCenter, @unchecked Sendable {
    private(set) var observedNames: [Notification.Name?] = []

    override func addObserver(
        forName name: Notification.Name?,
        object: Any?,
        queue: OperationQueue?,
        using block: @escaping @Sendable (Notification) -> Void
    ) -> any NSObjectProtocol {
        observedNames.append(name)
        return super.addObserver(forName: name, object: object, queue: queue, using: block)
    }
}
#endif

@MainActor
private final class ServiceDeps: RecurringOccurrencesServiceDeps {
    let generator = CountingGenerator()
    let changes = EventBroadcast<DocumentChanges>()
    let foreground = EventBroadcast<Void>()
    #if os(Android)
    let center = NotificationCenter()
    #else
    let center = RecordingNotificationCenter()
    #endif

    var generateRecurringOccurrencesUseCase: GenerateRecurringOccurrencesUseCase { generator }
    var notificationCenter: NotificationCenter { center }

    func storeChanges() -> AsyncStream<DocumentChanges> { changes.events() }
    func willEnterForeground() -> AsyncStream<Void> { foreground.events() }

    func waitUntilStoreIsReady() async {
        await generator.waitUntilStoreIsReady()
    }
}
