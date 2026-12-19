import Foundation
import StorageApi

@MainActor
final class FakeDocumentRecovery: DocumentRecovering {
    var repairError: Error?
    var actionError: Error?
    var onRepair: (() -> Void)?
    var preparedURL = URL(fileURLWithPath: "/tmp/new.keep")
    private(set) var log: [String] = []

    func repairLocalDocument() async throws {
        log.append("repair")
        if let repairError { throw repairError }
        onRepair?()
    }

    func moveToLocalStorage() async throws {
        log.append("moveToLocal")
        if let actionError { throw actionError }
    }

    func useLocalStorageFromThisDevice() async throws {
        log.append("useLocal")
        if let actionError { throw actionError }
    }

    func prepareNewSharedFile() async throws -> URL {
        log.append("prepare")
        if let actionError { throw actionError }
        return preparedURL
    }

    func adoptNewSharedFile(at url: URL) async throws {
        log.append("adopt")
        if let actionError { throw actionError }
    }

    func snapshotCurrentData() async throws { log.append("snapshot") }
    func deleteExpiredSnapshots() { log.append("deleteExpired") }
    func deleteAllSnapshots() { log.append("deleteAll") }
    func recheckOpenDocument() async { log.append("recheck") }
}
