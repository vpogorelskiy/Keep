import CoreUtilities
import Foundation
import StorageApi

/// Records what the code under test asked storage to do.
final class FakeSharing: CloudSharingConfigurable {
    // MARK: - Public Variables

    var linkedURL: URL?
    var openError: Error?
    var openCopyError: Error?
    var newDocumentURL = URL(fileURLWithPath: "/tmp/new.keep")
    let availability = ValueBroadcast<DocumentAvailability>(.available, bufferingPolicy: .unbounded)

    var sharingFileURL: URL? { linkedURL }
    var hasSharedFileLink: Bool { linkedURL != nil }
    var documentVersion: Data? { nil }
    var documentAvailability: DocumentAvailability { availability.value }
    func documentAvailabilityUpdates() -> AsyncStream<DocumentAvailability> { availability.updates() }
    func externalChanges() -> AsyncStream<DocumentChanges> { AsyncStream { $0.finish() } }

    // MARK: - Constructors

    init(log: @escaping (String) -> Void = { _ in }) {
        self.log = log
    }

    // MARK: - Public Methods

    func openExistingSharedFile(url: URL) async throws {
        if let openError { throw openError }
        log("open")
    }
    func resetToNewDocument() async throws { log("reset") }
    func configureSharedFile(folderURL: URL, fileName: String) async throws { log("configure \(fileName)") }
    func configureSharedFile(destinationURL: URL) async throws { log("configure \(destinationURL.lastPathComponent)") }
    func moveSharedDocumentToLocal() async throws { log("moveToLocal") }
    func openCopyLocally(from url: URL) async throws {
        if let openCopyError { throw openCopyError }
        log("openCopy")
    }
    func disableSharing() async throws { log("disable") }
    func writeTemporaryDocumentCopy() throws -> URL { newDocumentURL }
    func writeNewDocument(name: String) throws -> URL { newDocumentURL }
    func changesSinceLastReflected() -> DocumentChanges { .all }
    func markReflected(_ version: Data) {}
    func recheckOpenSharedFile() async {}
    func cancelOpening() {}

    // MARK: - Private Variables

    private let log: (String) -> Void
}

@MainActor
final class FakeRecovery: DocumentRecovering {
    // MARK: - Public Variables

    var snapshotError: Error?
    var moveError: Error?

    // MARK: - Constructors

    init(log: @escaping (String) -> Void = { _ in }) {
        self.log = log
    }

    // MARK: - Public Methods

    func snapshotCurrentData() async throws {
        if let snapshotError { throw snapshotError }
        log("snapshot")
    }

    func moveToLocalStorage() async throws {
        if let moveError { throw moveError }
        log("moveToLocalStorage")
    }
    func repairLocalDocument() async throws {}
    func useLocalStorageFromThisDevice() async throws {}
    func prepareNewSharedFile() async throws -> URL { URL(fileURLWithPath: "/tmp/a") }
    func adoptNewSharedFile(at url: URL) async throws {}
    func deleteExpiredSnapshots() {}
    func deleteAllSnapshots() {}
    func recheckOpenDocument() async {}

    // MARK: - Private Variables

    private let log: (String) -> Void
}

/// Answers inspections from a table; blocked URLs wait until released or cancelled.
/// Inspections run off the main actor, several at once, while the test changes the tables,
/// so every access goes through a lock.
final class FakeInspector: SpaceFileInspecting, @unchecked Sendable {
    // MARK: - Public Variables

    var results: [URL: SpaceFileFacts] {
        get { locked { state.results } }
        set { locked { state.results = newValue } }
    }

    var errors: [URL: DocumentOpenError] {
        get { locked { state.errors } }
        set { locked { state.errors = newValue } }
    }

    var blocked: Set<URL> {
        get { locked { state.blocked } }
        set { locked { state.blocked = newValue } }
    }

    var downloads: Set<URL> {
        get { locked { state.downloads } }
        set { locked { state.downloads = newValue } }
    }

    var linked: SpaceFileFacts? {
        get { locked { state.linked } }
        set { locked { state.linked = newValue } }
    }

    /// URLs whose inspection has returned or thrown, including after a cancellation.
    var finished: Set<URL> { locked { state.finished } }

    // MARK: - Public Methods

    func release(_ url: URL) {
        _ = locked { state.blocked.remove(url) }
    }

    func inspect(
        url: URL,
        onDownloading: @escaping @Sendable (String) -> Void
    ) async throws -> SpaceFileFacts {
        defer { _ = locked { state.finished.insert(url) } }
        if downloads.contains(url) { onDownloading(url.deletingPathExtension().lastPathComponent) }
        while blocked.contains(url) {
            try await Task.sleep(for: .milliseconds(5))
        }
        if let error = errors[url] { throw error }
        guard let facts = results[url] else { throw DocumentOpenError.missing }
        return facts
    }

    func linkedFileFacts() async -> SpaceFileFacts? { linked }

    // MARK: - Private Variables

    private struct State {
        var results: [URL: SpaceFileFacts] = [:]
        var errors: [URL: DocumentOpenError] = [:]
        var blocked: Set<URL> = []
        var downloads: Set<URL> = []
        var linked: SpaceFileFacts?
        var finished: Set<URL> = []
    }

    private let lock = NSLock()
    private var state = State()
}

// MARK: - Private Methods

private extension FakeInspector {
    func locked<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }
}
