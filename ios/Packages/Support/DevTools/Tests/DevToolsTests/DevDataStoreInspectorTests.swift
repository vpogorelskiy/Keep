#if ALLOW_IAP_BYPASS
import Combine
import CoreDomain
import StorageApi
import XCTest

@testable import DevTools

/// The Data Store Inspector's view model: sections become ready, a missing document is
/// not an error, and each section's failure stays inside that section.
@MainActor
final class DevDataStoreInspectorTests: XCTestCase {
    // MARK: - Tests

    func testNoDocumentOpen_ShowsUnavailable_LocalStoreStillShows() async throws {
        let sut = DevDataStoreInspector(deps: MockDeps())

        await sut.refreshNow()

        XCTAssertEqual(sut.documentSection, .unavailable)
        guard case .ready(let diagnostics) = sut.localStoreSection else {
            return XCTFail("the local store facts are missing without a document")
        }
        XCTAssertNil(diagnostics.fileURL, "the mock reports an in-memory store")
        XCTAssertFalse(diagnostics.syncedTables.isEmpty)
        XCTAssertEqual(sut.isComputing, false)
    }

    func testDocumentReady_ReportsCollectionsWithCountsAndChecksums() async throws {
        let deps = MockDeps()
        deps.mockDocumentDiagnostics.result = DocumentDiagnostics(
            fileURL: URL(fileURLWithPath: "/tmp/test.keep"),
            fileSizeBytes: 1234,
            formatVersion: 1
        )
        deps.mockDocumentDiagnostics.liveIds[.account] = ["cash"]
        deps.mockDocumentDiagnostics.tombstones[.account] = ["gone"]
        let sut = DevDataStoreInspector(deps: deps)

        await sut.refreshNow()

        guard case .ready(let facts) = sut.documentSection else {
            return XCTFail("document facts are missing: \(sut.documentSection)")
        }
        XCTAssertEqual(facts.fileURL.path, "/tmp/test.keep")
        XCTAssertEqual(facts.fileSizeBytes, 1234)
        XCTAssertEqual(facts.collections.map(\.collection), DocumentCollection.allCases)
        let account = try XCTUnwrap(facts.collections.first { $0.collection == .account })
        XCTAssertEqual(account.liveCount, 1)
        XCTAssertEqual(account.tombstoneCount, 1)
        XCTAssertEqual(facts.checksumHex.count, 64)
        XCTAssertEqual(account.checksumHex.count, 64)
    }

    func testDocumentDiagnosticsFailure_ShowsFailedSection_LocalStoreUnaffected() async throws {
        let deps = MockDeps()
        deps.mockDocumentDiagnostics.error = TestError("document closed between the calls")
        let sut = DevDataStoreInspector(deps: deps)

        await sut.refreshNow()

        guard case .failed(let message) = sut.documentSection else {
            return XCTFail("the document failure is missing: \(sut.documentSection)")
        }
        XCTAssertTrue(message.contains("document closed"))
        guard case .ready = sut.localStoreSection else {
            return XCTFail("the local store section must not fail with the document")
        }
    }

    func testLocalStoreDiagnosticsFailure_ShowsFailedSection_DocumentUnaffected() async throws {
        let deps = MockDeps()
        deps.mockLocalStoreDiagnostics.error = TestError("database is closed")
        deps.mockDocumentDiagnostics.result = DocumentDiagnostics(
            fileURL: URL(fileURLWithPath: "/tmp/test.keep"),
            fileSizeBytes: 1,
            formatVersion: 1
        )
        let sut = DevDataStoreInspector(deps: deps)

        await sut.refreshNow()

        guard case .failed(let message) = sut.localStoreSection else {
            return XCTFail("the local store failure is missing: \(sut.localStoreSection)")
        }
        XCTAssertTrue(message.contains("database is closed"))
        guard case .ready = sut.documentSection else {
            return XCTFail("the document section must not fail with the local store")
        }
    }

    // MARK: - Private Variables

    private struct TestError: Error, CustomStringConvertible {
        let description: String

        init(_ description: String) {
            self.description = description
        }
    }
}

// MARK: - Mocks

@MainActor
private final class MockDeps: DevDataStoreInspectorDeps {
    var syncableStorage: SyncableStorageProtocol { mockStorage }
    var documentDiagnostics: DocumentDiagnosticsProviding { mockDocumentDiagnostics }
    var localStoreDiagnostics: LocalStoreDiagnosticsProviding { mockLocalStoreDiagnostics }

    let mockStorage = MockSyncableStorage()
    let mockDocumentDiagnostics = MockDocumentDiagnostics()
    let mockLocalStoreDiagnostics = MockLocalStoreDiagnostics()
}

@MainActor
private final class MockDocumentDiagnostics: DocumentDiagnosticsProviding {
    var result: DocumentDiagnostics?
    var error: Error?
    var liveIds: [DocumentCollection: Set<String>] = [:]
    var tombstones: [DocumentCollection: Set<String>] = [:]

    func documentDiagnostics() throws -> DocumentDiagnostics? {
        if let error { throw error }
        return result
    }

    func liveEntityIds(collection: DocumentCollection) throws -> Set<String> {
        liveIds[collection] ?? []
    }

    func tombstoneIds(collection: DocumentCollection) throws -> Set<String> {
        tombstones[collection] ?? []
    }
}

@MainActor
private final class MockLocalStoreDiagnostics: LocalStoreDiagnosticsProviding {
    var error: Error?

    func localStoreDiagnostics() async throws -> LocalStoreDiagnostics {
        if let error { throw error }
        return LocalStoreDiagnostics(
            fileURL: nil,
            fileSizeBytes: nil,
            walFileSizeBytes: nil,
            syncedTables: DocumentCollection.allCases.map { collection in
                LocalTableDiagnostics(name: collection.rawValue, rowCount: 0, contentChecksumHex: String(repeating: "0", count: 64))
            },
            localOnlyTables: [LocalTableDiagnostics(name: "favorite", rowCount: 0, contentChecksumHex: String(repeating: "0", count: 64))],
            contentChecksumHex: String(repeating: "0", count: 64)
        )
    }
}

@MainActor
private final class MockSyncableStorage: SyncableStorageProtocol {
    func save<T: Codable>(_ entity: T, id: String) async throws {
        fatalError("the inspector never saves")
    }

    func saveBatch<T: Codable>(_ items: [(entity: T, id: String)]) -> AsyncThrowingStream<Int, Error> {
        fatalError("the inspector never saves batches")
    }

    func fetch<T: Codable>(id: String) async throws -> T? {
        nil
    }

    func fetchAll<T: Codable>(type: T.Type) async throws -> [T] {
        []
    }

    func delete<T: Codable>(id: String, type: T.Type) async throws {
        fatalError("the inspector never deletes")
    }

    func deleteBatch<T: Codable>(ids: [String], type: T.Type) async throws {
        fatalError("the inspector never deletes batches")
    }

    func restoreDeleted<T: Codable>(ids: [String], type: T.Type) async throws {
        fatalError("the inspector never restores")
    }

    func isDeleted(collection: DocumentCollection, id: String) async throws -> Bool {
        false
    }

    var syncStatusPublisher: AnyPublisher<SyncStatus, Never> {
        fatalError("the inspector does not observe sync status")
    }

    func syncNow() async throws {
        fatalError("the inspector never syncs")
    }
}
#endif
