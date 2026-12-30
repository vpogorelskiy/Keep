import CoreDomain
import CoreUtilities
import Foundation
import TestSupport
@testable import Transactions
import TransactionsApi
import XCTest

/// The app icon's badge follows the number of drafts (ADR 0069).
@MainActor
final class DraftBadgeUpdaterTests: XCTestCase {
    private var deps: TestDraftBadgeUpdaterDeps!
    private var sut: DraftBadgeUpdater!

    override func setUp() async throws {
        try await super.setUp()
        deps = TestDraftBadgeUpdaterDeps()
        sut = DraftBadgeUpdater(deps: deps)
    }

    override func tearDown() async throws {
        sut = nil
        deps = nil
        try await super.tearDown()
    }

    func testStart_setsTheStoredDraftCount() async {
        deps.drafts.send(makeDrafts(3))

        sut.start()

        await waitUntil { self.deps.setter.counts == [3] }
    }

    func testStart_withoutDrafts_clearsTheBadge() async {
        deps.drafts.send([])

        sut.start()

        await waitUntil { self.deps.setter.counts == [0] }
    }

    func testDraftAddedDeletedAndAllDeleted_followsTheCount() async {
        deps.drafts.send(makeDrafts(1))
        sut.start()
        await waitUntil { self.deps.setter.counts == [1] }

        deps.drafts.send(makeDrafts(2))
        await waitUntil { self.deps.setter.counts.last == 2 }
        deps.drafts.send(makeDrafts(1))
        await waitUntil { self.deps.setter.counts.last == 1 }
        deps.drafts.send([])
        await waitUntil { self.deps.setter.counts.last == 0 }

        XCTAssertEqual(deps.setter.counts, [1, 2, 1, 0])
    }

    func testDraftChangedWithoutCountChange_doesNotSetTheBadgeAgain() async throws {
        deps.drafts.send(makeDrafts(2))
        sut.start()
        await waitUntil { self.deps.setter.counts == [2] }

        // A draft filled in or edited: same count.
        deps.drafts.send(makeDrafts(2, idPrefix: "edited"))
        // Nothing to wait for: let the hop to the main queue and the write run.
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(deps.setter.counts, [2])
    }

    func testAppBecameActive_setsTheLastCountAgain() async {
        deps.drafts.send(makeDrafts(2))
        sut.start()
        await waitUntil { self.deps.setter.counts == [2] }

        deps.becameActive.send(())

        await waitUntil { self.deps.setter.counts == [2, 2] }
    }

    func testAppBecameActive_beforeTheDraftsWereRead_setsNothing() async throws {
        sut.start()

        deps.becameActive.send(())
        // Nothing to wait for: let the hop to the main queue run.
        try await Task.sleep(nanoseconds: 100_000_000)

        XCTAssertEqual(deps.setter.counts, [])
    }

    func testStart_twice_subscribesOnce() async {
        deps.drafts.send(makeDrafts(1))
        sut.start()
        sut.start()
        await waitUntil { self.deps.setter.counts == [1] }

        deps.drafts.send(makeDrafts(4))

        await waitUntil { self.deps.setter.counts == [1, 4] }
    }

    func testReleasing_stopsReadingTheStreams() async {
        deps.drafts.send(makeDrafts(2))
        sut.start()
        XCTAssertEqual(deps.becameActive.readerCount, 1)

        sut = nil

        await waitUntil { self.deps.becameActive.readerCount == 0 && self.deps.drafts.activeStreamCount == 0 }
    }

    func testSetBadgeFails_isLoggedAndTheNextCountIsStillSet() async {
        deps.setter.failuresLeft = 1
        deps.drafts.send(makeDrafts(2))
        sut.start()
        await waitUntil { self.deps.setter.failedCounts == [2] }
        XCTAssertEqual(deps.setter.counts, [])

        deps.drafts.send(makeDrafts(3))

        await waitUntil { self.deps.setter.counts == [3] }
    }

    func testSetBadgeFails_appBecameActive_triesTheSameCountAgain() async {
        deps.setter.failuresLeft = 1
        deps.drafts.send(makeDrafts(2))
        sut.start()
        await waitUntil { self.deps.setter.failedCounts == [2] }

        deps.becameActive.send(())

        await waitUntil { self.deps.setter.counts == [2] }
    }
}

// MARK: - Private Methods

private extension DraftBadgeUpdaterTests {
    func makeDrafts(
        _ count: Int,
        idPrefix: String = "draft"
    ) -> [TransactionDraft] {
        (0..<count).map { index in
            TransactionDraft(
                transaction: Transaction(
                    id: "\(idPrefix)-\(index)",
                    type: .expense,
                    fromAmount: 100,
                    fromAccountId: "account",
                    isDraft: true
                ),
                spokenText: ""
            )
        }
    }
}

@MainActor
private final class TestDraftBadgeUpdaterDeps: DraftBadgeUpdaterDeps {
    // MARK: - Public Variables

    /// Like the repository: replays the stored drafts to a new reader, nothing before the first read.
    let drafts = AsyncStreamStub<[TransactionDraft]>()
    let becameActive = EventBroadcast<Void>()
    let setter = MockBadgeSetter()

    var observeDraftsUseCase: ObserveDraftsUseCase { StubObserveDrafts(drafts: drafts) }
    var badgeSetter: any AppBadgeSetting { setter }

    func appBecameActive() -> AsyncStream<Void> { becameActive.events() }
}

private struct StubObserveDrafts: ObserveDraftsUseCase {
    let drafts: AsyncStreamStub<[TransactionDraft]>

    func execute() -> AsyncStream<[TransactionDraft]> {
        drafts.makeStream()
    }
}
