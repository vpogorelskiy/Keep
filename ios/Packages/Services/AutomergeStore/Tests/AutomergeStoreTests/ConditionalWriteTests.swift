import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
import CoreDomain
import StorageApi
import TestSupport
import XCTest

/// The store over a conditional-write provider (an ETag, like Google Drive): a write against an
/// outdated version merges the newer remote file and retries (ADR 0073).
final class ConditionalWriteTests: XCTestCase {
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    @MainActor
    func testSave_RemoteChangedSinceOpen_MergesRetriesAndPublishesTheChange() async throws {
        let file = try makeFile()
        let (sut, _) = makeStore(file)
        try await sut.configure()
        let published = StreamRecorder(sut.externalChanges())
        defer { published.stop() }
        file.writeRemotely(try remoteContents(file, adding: "remote"))

        try await sut.save(makeTransaction(id: "local"), id: "local")

        XCTAssertEqual(file.mismatchCount, 1)
        XCTAssertEqual(file.writeCount, 1)
        await waitUntil { published.values == [.entities([.transaction: ["remote"]])] }
        // Asserting that no second change follows: let the reader take what is still buffered.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(published.values, [.entities([.transaction: ["remote"]])])
        let written = try SpaceDocument(contents: file.remoteContents)
        XCTAssertEqual(try transactionIds(in: written.automerge), ["local", "remote"])
        let fetched: Transaction? = try await sut.fetch(id: "remote")
        XCTAssertNotNil(fetched)
    }

    func testSave_RemoteKeepsChanging_GivesUpWithSaveFailedAndTracksIt() async throws {
        let file = try makeFile()
        let (sut, analytics) = makeStore(file)
        try await sut.configure()
        var remoteIndex = 0
        file.beforeWrite = { [unowned self] in
            remoteIndex += 1
            // Another device writes before every attempt.
            file.writeRemotely((try? remoteContents(file, adding: "remote-\(remoteIndex)")) ?? file.remoteContents)
        }

        do {
            try await sut.save(makeTransaction(id: "local"), id: "local")
            XCTFail("expected the save to fail")
        } catch {
            XCTAssertEqual(error as? AutomergeStoreError, .saveFailed)
        }

        XCTAssertEqual(file.writeCount, 0)
        XCTAssertEqual(file.mismatchCount, 4, "the first attempt and three retries")
        XCTAssertEqual(analytics.recordedErrorMetadata, [["layer": "automerge", "operation": "save"]])
    }

    func testSave_WriteThrows_FailsWithSaveFailedAndTracksIt() async throws {
        let file = try makeFile()
        let (sut, analytics) = makeStore(file)
        try await sut.configure()
        file.failsWrites = true

        do {
            try await sut.save(makeTransaction(id: "local"), id: "local")
            XCTFail("expected the save to fail")
        } catch {
            XCTAssertEqual(error as? AutomergeStoreError, .saveFailed)
        }

        XCTAssertEqual(analytics.recordedErrorMetadata, [["layer": "automerge", "operation": "save"]])
    }

    @MainActor
    func testSave_FileKeepsTheChanges_SucceedsAndReportsTheFileBehindOnce() async throws {
        let file = try makeFile()
        file.keepsFailedWrites = true
        let (sut, analytics) = makeStore(file)
        try await sut.configure()
        let statuses = StreamRecorder(sut.syncStatusUpdates())
        defer { statuses.stop() }
        await waitUntil { statuses.values == [.idle] }
        file.failsWrites = true

        try await sut.save(makeTransaction(id: "first"), id: "first")
        try await sut.save(makeTransaction(id: "second"), id: "second")

        await waitUntil { statuses.values.count == 2 }
        guard case .error = statuses.values.last else { return XCTFail("expected .error, got \(statuses.values)") }
        XCTAssertEqual(analytics.recordedErrorMetadata, [["layer": "automerge", "operation": "save"]])

        file.failsWrites = false
        file.delegate?.spaceFileNeedsWrite()

        await waitUntil { statuses.values.last == .synced }
        let written = try SpaceDocument(contents: file.remoteContents)
        XCTAssertEqual(try transactionIds(in: written.automerge), ["first", "second"])
    }

    func testSave_NewerRemoteIsUnreadable_FailsWithSaveFailedAndKeepsTheRemote() async throws {
        let file = try makeFile()
        let (sut, analytics) = makeStore(file)
        try await sut.configure()
        file.writeRemotely(Data("not automerge".utf8))

        do {
            try await sut.save(makeTransaction(id: "local"), id: "local")
            XCTFail("expected the save to fail")
        } catch {
            XCTAssertEqual(error as? AutomergeStoreError, .saveFailed)
        }

        XCTAssertEqual(file.remoteContents, Data("not automerge".utf8))
        XCTAssertEqual(analytics.recordedErrorMetadata, [["layer": "automerge", "operation": "save"]])
    }

    @MainActor
    func testRemoteContentsFromTheFile_ReachExternalChanges() async throws {
        let file = try makeFile()
        let (sut, _) = makeStore(file)
        try await sut.configure()
        let published = StreamRecorder(sut.externalChanges())
        defer { published.stop() }

        try file.delegate?.spaceFileDidReceiveRemoteContents(try remoteContents(file, adding: "remote"))

        await waitUntil { published.values == [.entities([.transaction: ["remote"]])] }
        // Asserting that no second change follows: let the reader take what is still buffered.
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertEqual(published.values, [.entities([.transaction: ["remote"]])])
        let fetched: Transaction? = try await sut.fetch(id: "remote")
        XCTAssertNotNil(fetched)
    }
}

// MARK: - Private Methods

private extension ConditionalWriteTests {
    func makeFile() throws -> ConditionalSpaceFile {
        ConditionalSpaceFile(
            url: URL(fileURLWithPath: "/remote/space.keep"),
            contents: DocumentSchema.makeEmptyDocument().save()
        )
    }

    func makeStore(_ file: ConditionalSpaceFile) -> (AutomergeStoreImpl, SpyAnalyticsService) {
        let analytics = SpyAnalyticsService()
        let store = AutomergeStoreImpl.makeForTesting(analytics: analytics, fileProvider: SingleFileProvider(file: file))
        return (store, analytics)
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

    func transactionIds(in document: Document) throws -> [String] {
        try AutomergeEntityReader()
            .read(Transaction.self, collection: DocumentCollection.transaction.rawValue, from: document)
            .map(\.id)
            .sorted()
    }
}
