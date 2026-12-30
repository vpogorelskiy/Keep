import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import StorageApi
import TestSupport
import XCTest

/// The store's three streams: availability, sync status and merged external changes.
@MainActor
final class AutomergeStoreStreamsTests: XCTestCase {
    // MARK: - Tests

    func testAvailability_StartsWithTheCurrentValueThenEveryTransitionOnce() async throws {
        let sut = makeStore()
        // Not read until the open is over: the reader must still get every transition, in order.
        let stream = sut.documentAvailabilityUpdates()

        try await sut.configure()
        let availability = StreamRecorder(stream)
        defer { availability.stop() }

        await waitUntil { availability.values == [.closed, .opening(isDownloading: false), .available] }
    }

    func testAvailability_ANewReaderStartsWithTheCurrentValue() async throws {
        let sut = makeStore()
        try await sut.configure()

        let availability = StreamRecorder(sut.documentAvailabilityUpdates())
        defer { availability.stop() }

        await waitUntil { availability.values == [.available] }
    }

    func testSyncStatus_StartsIdleThenReportsTheSync() async throws {
        let sut = makeStore()
        let status = StreamRecorder(sut.syncStatusUpdates())
        defer { status.stop() }
        await waitUntil { status.values == [.idle] }
        try await sut.configure()

        try await sut.syncNow()

        await waitUntil { status.values == [.idle, .synced] }
    }

    func testExternalChanges_ABusyReaderGetsEveryChangeInOrder() async throws {
        let file = makeFile()
        let sut = makeStore(file: file)
        try await sut.configure()
        let stream = sut.externalChanges()

        try file.delegate?.spaceFileDidReceiveRemoteContents(try remoteContents(file, adding: "r1"))
        try file.delegate?.spaceFileDidReceiveRemoteContents(try remoteContents(file, adding: "r2"))
        let changes = StreamRecorder(stream)
        defer { changes.stop() }

        await waitUntil {
            changes.values == [.entities([.transaction: ["r1"]]), .entities([.transaction: ["r2"]])]
        }
    }

    func testStreams_EndWhenTheReaderIsCancelled() async {
        let sut = makeStore()
        let availability = StreamRecorder(sut.documentAvailabilityUpdates())
        let status = StreamRecorder(sut.syncStatusUpdates())
        let changes = StreamRecorder(sut.externalChanges())

        availability.stop()
        status.stop()
        changes.stop()

        await waitUntil { availability.hasFinished && status.hasFinished && changes.hasFinished }
    }

    // MARK: - Private Variables

    private let date = Date(timeIntervalSince1970: 1_700_000_000)
}

// MARK: - Private Methods

private extension AutomergeStoreStreamsTests {
    func makeFile() -> ConditionalSpaceFile {
        ConditionalSpaceFile(
            url: URL(fileURLWithPath: "/remote/space.keep"),
            contents: DocumentSchema.makeEmptyDocument().save()
        )
    }

    func makeStore(file: ConditionalSpaceFile? = nil) -> AutomergeStoreImpl {
        AutomergeStoreImpl.makeForTesting(
            analytics: SpyAnalyticsService(),
            fileProvider: SingleFileProvider(file: file ?? makeFile())
        )
    }

    /// The remote file with a transaction another device added.
    func remoteContents(
        _ file: ConditionalSpaceFile,
        adding id: String
    ) throws -> Data {
        let document = try Document(file.remoteContents)
        _ = try AutomergeDiffWriter().write(
            makeTransaction(id: id),
            collection: DocumentCollection.transaction.rawValue,
            id: id,
            into: document
        )
        return document.save()
    }

    func makeTransaction(id: String) -> Transaction {
        Transaction(
            id: id,
            type: .expense,
            fromAmount: 10,
            fromAccountId: "cash",
            date: date,
            createdAt: date,
            updatedAt: date
        )
    }
}
