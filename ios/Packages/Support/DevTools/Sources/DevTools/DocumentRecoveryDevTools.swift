#if ALLOW_IAP_BYPASS
import CoreUtilities
import Foundation
import Observation
import StorageApi

/// Services `DocumentRecoveryDevTools` needs, supplied by the composition root.
@MainActor
protocol DocumentRecoveryDevToolsDeps {
    var cloudSharing: CloudSharingConfigurable { get }
    var failureSimulator: DocumentFailureSimulating? { get }
    var documentRecovery: DocumentRecovering { get }
    var userDefaultsStorage: UserDefaultsStorageProtocol { get }
    /// Tries opening the space file again.
    func retryDocumentOpen() async
}

/// Developer tools that make the recovery screen appear for real (Settings → Developer → Space File
/// Recovery). A shared file inside the app stands in for the iCloud one, so breaking it is safe.
@MainActor
@Observable
final class DocumentRecoveryDevTools {
    typealias Deps = DocumentRecoveryDevToolsDeps

    // MARK: - Public Variables

    private(set) var isUsingTestFile = false
    private(set) var hasSharedFileLink = false
    private(set) var isDocumentOpen = false
    private(set) var message: String?
    var keepsFailingTryAgain = false {
        didSet { deps.failureSimulator?.keepsFailingOpens = keepsFailingTryAgain }
    }
    var slowsNextOpen = false {
        didSet { deps.failureSimulator?.slowsNextOpen = slowsNextOpen }
    }

    /// A file the recovery screen's "new file saved" follow-up shows, saved from the developer
    /// tools; held until the recovery screen shows it.
    private(set) var pendingNewFileSavedURL: URL?

    /// A real shared space is linked, so what the recovery screen does would affect it.
    var hasRealSharedFileLink: Bool {
        hasSharedFileLink && !isUsingTestFile
    }

    // MARK: - Constructors

    init(deps: Deps) {
        self.deps = deps
    }

    // MARK: - Public Methods

    func refresh() {
        hasSharedFileLink = deps.cloudSharing.hasSharedFileLink
        isDocumentOpen = deps.cloudSharing.documentAvailability == .available
        isUsingTestFile = isLinkedToTestFile
        keepsFailingTryAgain = deps.failureSimulator?.keepsFailingOpens ?? false
        slowsNextOpen = deps.failureSimulator?.slowsNextOpen ?? false
    }

    func useTestSharedFile() async {
        await perform(Constants.linkedMessage) {
            let previousLink: Data? = self.deps.userDefaultsStorage.value(forKey: .iCloudSharingBookmark)
            self.defaults.set(previousLink, forKey: Keys.previousLink)
            try FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
            let copy = try self.deps.cloudSharing.writeTemporaryDocumentCopy()
            try Data(contentsOf: copy).write(to: Self.testFileURL, options: .atomic)
            try await self.deps.cloudSharing.configureSharedFile(destinationURL: Self.testFileURL)
            self.defaults.set(true, forKey: Keys.usesTestFile)
        }
    }

    /// Goes back to the link or local file used before the test file.
    func stopUsingTestFile() async {
        await perform(Constants.leftTestFileMessage) {
            if let previousLink = self.defaults.data(forKey: Keys.previousLink) {
                self.deps.userDefaultsStorage.set(previousLink, forKey: .iCloudSharingBookmark)
                guard let url = self.deps.cloudSharing.sharingFileURL else {
                    throw DocumentOpenError.sharedFileUnreachable
                }
                try await self.deps.cloudSharing.openExistingSharedFile(url: url)
            } else {
                try await self.deps.cloudSharing.disableSharing()
            }
            self.clearTestFile()
        }
    }

    func deleteTestFile() async {
        await perform(Constants.brokenMessage) {
            try self.keepBackupOfTestFile()
            // Not coordinated: a coordinated delete of the open file waits on the document's own
            // close and save, and never finishes. The foreground re-check finds the file gone.
            try FileManager.default.removeItem(at: Self.testFileURL)
        }
    }

    func corruptTestFile() async {
        await perform(Constants.brokenMessage) {
            try self.keepBackupOfTestFile()
            try await self.coordinatedWrite(options: .forReplacing) { try Constants.garbage.write(to: $0, options: .atomic) }
        }
    }

    func simulateFileProblem(after delay: Duration = .zero) {
        Task {
            try? await Task.sleep(for: delay)
            await deps.failureSimulator?.simulateFileProblemNow()
            refresh()
        }
    }

    func previewNewFileSaved() async {
        await perform(nil) {
            self.pendingNewFileSavedURL = try await self.deps.documentRecovery.prepareNewSharedFile()
        }
    }

    /// Marks the "new file saved" follow-up as shown.
    func clearPendingNewFileSavedURL() {
        pendingNewFileSavedURL = nil
    }

    /// Ends every simulation and reopens the file, repairing the test file first if it was broken.
    func stopSimulation() async {
        keepsFailingTryAgain = false
        slowsNextOpen = false
        do {
            try restoreTestFileIfBroken()
        } catch {
            Logger.shared.error("[DocumentRecoveryDevTools] restoring the test file failed: \(error)")
        }
        if deps.cloudSharing.documentAvailability != .available {
            await deps.retryDocumentOpen()
        }
        refresh()
    }

    // MARK: - Private Variables

    private let deps: Deps
    private let defaults = UserDefaults.standard

    private var isLinkedToTestFile: Bool {
        guard defaults.bool(forKey: Keys.usesTestFile), deps.cloudSharing.hasSharedFileLink else { return false }
        // A deleted file's link doesn't resolve, and it is still the test file.
        guard let url = deps.cloudSharing.sharingFileURL else { return true }
        return url.lastPathComponent == Self.testFileURL.lastPathComponent
    }

    private static var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Constants.directoryName, isDirectory: true)
    }

    private static var testFileURL: URL {
        directory.appendingPathComponent(Constants.testFileName)
    }

    private static var backupFileURL: URL {
        directory.appendingPathComponent(Constants.backupFileName)
    }

    private enum Keys {
        static let usesTestFile = "dev.recovery.usesTestFile"
        static let previousLink = "dev.recovery.previousLink"
        static let testFileBroken = "dev.recovery.testFileBroken"
    }

    private enum Constants {
        static let directoryName = "DevRecovery"
        static let testFileName = "Test Space.keep"
        static let backupFileName = "Test Space.backup.keep"
        static let garbage = Data("not an automerge document".utf8)
        static let linkedMessage = "Now using the test shared file."
        static let leftTestFileMessage = "Back to the previous file."
        static let brokenMessage = "Done. Send the app to the background and reopen it."
    }
}

// MARK: - Private Methods

private extension DocumentRecoveryDevTools {
    func perform(_ successMessage: String?, _ operation: @escaping () async throws -> Void) async {
        do {
            try await operation()
            message = successMessage
        } catch {
            Logger.shared.error("[DocumentRecoveryDevTools] action failed: \(error)")
            message = String(describing: error)
        }
        refresh()
    }

    func keepBackupOfTestFile() throws {
        try? FileManager.default.removeItem(at: Self.backupFileURL)
        try FileManager.default.copyItem(at: Self.testFileURL, to: Self.backupFileURL)
        defaults.set(true, forKey: Keys.testFileBroken)
    }

    /// Coordinated, so the open document hears about it the way it would from iCloud. Off the main
    /// thread: the open document needs that thread to respond, so waiting on it there deadlocks.
    func coordinatedWrite(
        options: NSFileCoordinator.WritingOptions,
        _ write: @escaping @Sendable (URL) throws -> Void
    ) async throws {
        let fileURL = Self.testFileURL
        try await Task.detached(priority: .userInitiated) {
            var coordinationError: NSError?
            var writeError: Error?
            NSFileCoordinator(filePresenter: nil).coordinate(
                writingItemAt: fileURL,
                options: options,
                error: &coordinationError
            ) { url in
                do {
                    try write(url)
                } catch {
                    writeError = error
                }
            }
            if let failure = coordinationError ?? writeError {
                throw failure
            }
        }.value
    }

    func restoreTestFileIfBroken() throws {
        guard defaults.bool(forKey: Keys.testFileBroken) else { return }
        try? FileManager.default.removeItem(at: Self.testFileURL)
        try FileManager.default.copyItem(at: Self.backupFileURL, to: Self.testFileURL)
        // The link to a deleted file no longer resolves.
        let link = try Self.testFileURL.bookmarkData(
            options: [.minimalBookmark],
            includingResourceValuesForKeys: nil,
            relativeTo: nil
        )
        deps.userDefaultsStorage.set(link, forKey: .iCloudSharingBookmark)
        defaults.set(false, forKey: Keys.testFileBroken)
    }

    func clearTestFile() {
        defaults.removeObject(forKey: Keys.usesTestFile)
        defaults.removeObject(forKey: Keys.previousLink)
        defaults.removeObject(forKey: Keys.testFileBroken)
        try? FileManager.default.removeItem(at: Self.directory)
    }
}
#endif
