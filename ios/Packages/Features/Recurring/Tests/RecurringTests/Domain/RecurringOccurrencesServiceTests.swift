import Combine
import CoreDomain
import Foundation
import RecurringApi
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
        deps.storeChanges.send(())
        await waitUntil { self.deps.generator.runCount == 4 }
    }

    func testBurstDuringARun_coalescesIntoOneMoreRun() async {
        deps.generator.holdsRuns = true
        sut.start()
        await waitUntil { self.deps.generator.runCount == 1 }

        for _ in 0..<5 { deps.storeChanges.send(()) }
        deps.foreground.send(())
        deps.generator.holdsRuns = false
        deps.generator.releaseHeldRun()

        await waitUntil { self.deps.generator.runCount == 2 }
        // Nothing to wait for: no third run may follow.
        try? await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertEqual(deps.generator.runCount, 2)
    }

    func testEveryRun_publishesItsReport() async {
        var reports: [RecurringOccurrencesReport] = []
        let subscription = sut.runCompletedPublisher.sink { reports.append($0) }
        deps.generator.report = RecurringOccurrencesReport(draftsCreated: ["d1"])

        sut.start()
        await waitUntil { reports.count == 1 }
        let report = await sut.runNow()

        XCTAssertEqual(report.draftsCreated, ["d1"])
        XCTAssertEqual(reports.count, 2)
        subscription.cancel()
    }

    func testStartTwice_subscribesOnce() async {
        sut.start()
        sut.start()
        await waitUntil { self.deps.generator.runCount == 1 }

        deps.storeChanges.send(())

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

@MainActor
private final class ServiceDeps: RecurringOccurrencesServiceDeps {
    let generator = CountingGenerator()
    let storeChanges = PassthroughSubject<Void, Never>()
    let foreground = PassthroughSubject<Void, Never>()
    let center = NotificationCenter()

    var generateRecurringOccurrencesUseCase: GenerateRecurringOccurrencesUseCase { generator }
    var relevantStoreChangesPublisher: AnyPublisher<Void, Never> { storeChanges.eraseToAnyPublisher() }
    var willEnterForegroundPublisher: AnyPublisher<Void, Never> { foreground.eraseToAnyPublisher() }
    var notificationCenter: NotificationCenter { center }

    func waitUntilStoreIsReady() async {
        await generator.waitUntilStoreIsReady()
    }
}
