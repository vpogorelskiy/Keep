import AutomergeStoreApi
import CoreUtilities
import UIKit

/// UIDocument subclass that moves the bytes of a space file between the file and its
/// `SpaceFileDelegate` (the store). It never reads the bytes.
///
/// UIDocument handles all NSFileCoordinator/NSFilePresenter machinery, which gives us:
/// - Proper iCloud file coordination (reads block until iCloud has downloaded the latest version)
/// - Automatic external-change detection (iOS calls `load(fromContents:ofType:)` when another
///   device modifies the shared file in iCloud Drive)
/// - Collaboration-link routing (iOS routes iCloud collaboration invites to document-based apps)
final class KeepDocument: UIDocument {
    // MARK: - Public Variables

    /// Receives the file's bytes and supplies the bytes to save. Set before `open`.
    weak var spaceFileDelegate: SpaceFileDelegate?

    /// The error that made the last `open` fail, so the caller can tell the user why.
    private(set) var lastError: Error?

    /// The first `load(fromContents:)` handed the file's bytes to the delegate.
    private(set) var hasLoaded = false

    // MARK: - Constructors

    override init(fileURL url: URL) {
        super.init(fileURL: url)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(documentStateChanged),
            name: UIDocument.stateChangedNotification,
            object: self
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
    }

    // MARK: - UIDocument overrides

    override func contents(forType typeName: String) throws -> Any {
        guard let spaceFileDelegate else { throw KeepDocumentError.notLoaded }
        return try spaceFileDelegate.spaceFileContentsForWrite() as NSData
    }

    /// Never brings back a file that was deleted while open: autosave would otherwise recreate it.
    override func save(
        to url: URL,
        for saveOperation: UIDocument.SaveOperation,
        completionHandler: ((Bool) -> Void)? = nil
    ) {
        guard saveOperation != .forOverwriting || FileManager.default.fileExists(atPath: url.path) else {
            Logger.shared.error("KeepDocument: not saving '\(url.lastPathComponent)': the file is gone")
            completionHandler?(false)
            return
        }
        super.save(to: url, for: saveOperation, completionHandler: completionHandler)
    }

    override func load(fromContents contents: Any, ofType typeName: String?) throws {
        Logger.shared.info("KeepDocument.load(fromContents:) called — state: \(documentState.rawValue), data type: \(type(of: contents)), loaded before: \(hasLoaded)")
        guard let data = contents as? Data else {
            Logger.shared.error("KeepDocument.load: contents is not Data — got \(type(of: contents))")
            throw KeepDocumentError.invalidData
        }
        guard let spaceFileDelegate else {
            Logger.shared.error("KeepDocument.load: no delegate for '\(fileURL.lastPathComponent)'")
            throw KeepDocumentError.notLoaded
        }
        if hasLoaded {
            // Another device changed the file: the delegate merges it.
            try spaceFileDelegate.spaceFileDidReceiveRemoteContents(data)
        } else {
            try spaceFileDelegate.spaceFileDidOpen(with: data)
            hasLoaded = true
            Logger.shared.info("KeepDocument: loaded '\(fileURL.lastPathComponent)' (\(data.count) bytes)")
        }
    }

    override func handleError(_ error: Error, userInteractionPermitted: Bool) {
        Logger.shared.error("KeepDocument handleError — state: \(documentState.rawValue), error: \(error)")
        lastError = error
    }
}

// MARK: - Private Methods

private extension KeepDocument {
    @objc
    func documentStateChanged() {
        guard documentState.contains(.inConflict) else { return }
        spaceFileDelegate?.spaceFileDidDetectConflictCopies()
    }

    /// Folds the appended change chunks into one full save while the app isn't in use.
    @objc
    func applicationDidEnterBackground() {
        guard !documentState.contains(.closed) else { return }
        // A save here would bring back a shared file that was deleted while the app ran.
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        guard spaceFileDelegate?.spaceFileShouldCompactBeforeSuspending() == true else { return }
        let application = UIApplication.shared
        var taskId = UIBackgroundTaskIdentifier.invalid
        taskId = application.beginBackgroundTask { application.endBackgroundTask(taskId) }
        save(to: fileURL, for: .forOverwriting) { success in
            Logger.shared.info("KeepDocument: compacted '\(self.fileURL.lastPathComponent)' on background — success: \(success)")
            application.endBackgroundTask(taskId)
        }
    }
}

// MARK: - Errors

enum KeepDocumentError: Error {
    /// No delegate to take or supply the bytes.
    case notLoaded
    case invalidData
    /// `UIDocument.save` reported failure.
    case saveFailed
}
