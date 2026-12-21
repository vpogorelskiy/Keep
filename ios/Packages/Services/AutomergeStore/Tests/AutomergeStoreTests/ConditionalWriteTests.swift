import Automerge
@testable import AutomergeStore
import AutomergeStoreApi
#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreDomain
import StorageApi
import TestSupport
import XCTest

/// The store over a conditional-write provider (an ETag, like Google Drive): a write against an
/// outdated version merges the newer remote file and retries (ADR 0073).
final class ConditionalWriteTests: XCTestCase {
    var cancellables: Set<AnyCancellable> = []
    let date = Date(timeIntervalSince1970: 1_700_000_000)

    override func tearDown() {
        cancellables.removeAll()
        super.tearDown()
    }

    func testSave_RemoteChangedSinceOpen_MergesRetriesAndPublishesTheChange() async throws {
        let file = try makeFile()
        let (sut, _) = makeStore(file)
        try await sut.configure()
        var published: [DocumentChanges] = []
        sut.externalChangesPublisher.sink { published.append($0) }.store(in: &cancellables)
        file.writeRemotely(try remoteContents(file, adding: "remote"))

        try await sut.save(makeTransaction(id: "local"), id: "local")

        XCTAssertEqual(file.mismatchCount, 1)
        XCTAssertEqual(file.writeCount, 1)
        XCTAssertEqual(published, [.entities([.transaction: ["remote"]])])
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

    func testRemoteContentsFromTheFile_ReachExternalChangesPublisher() async throws {
        let file = try makeFile()
        let (sut, _) = makeStore(file)
        try await sut.configure()
        var published: [DocumentChanges] = []
        sut.externalChangesPublisher.sink { published.append($0) }.store(in: &cancellables)

        try file.delegate?.spaceFileDidReceiveRemoteContents(try remoteContents(file, adding: "remote"))

        await waitUntil { published == [.entities([.transaction: ["remote"]])] }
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
