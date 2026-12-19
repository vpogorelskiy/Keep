import Automerge
import CoreUtilities
import StorageApi
import UIKit

/// A `UIDocument` that wraps an Automerge `Document`.
///
/// `UIDocument` handles the `NSFileCoordinator` and `NSFilePresenter` machinery, which provides:
/// - iCloud file coordination: reads block until iCloud has downloaded the latest version.
/// - External-change detection: iOS calls `load(fromContents:ofType:)` when another device modifies
///   the shared file in iCloud Drive.
/// - Collaboration-link routing: iOS routes iCloud collaboration invites to document-based apps.
final class KeepDocument: UIDocument {
    // MARK: - Internal State

    /// The live Automerge document.
    ///
    /// Inject it before calling `save(to:for:)` to seed a new file with existing data. Leave it `nil`
    /// to have `load(fromContents:ofType:)` populate it on open.
    private(set) var automergeDoc: Document?

    /// Called once, when the document is first opened from disk.
    ///
    /// That is the first call to `load(fromContents:ofType:)` with `automergeDoc == nil`.
    var onLoad: ((Document) -> Void)?

    /// Called when an external change was merged in, with the entities it touched.
    ///
    /// Changes arrive through later `load(fromContents:ofType:)` calls, or as iCloud conflict versions
    /// merged while the document is open.
    var onExternalChange: ((DocumentChanges) -> Void)?

    /// Merges iCloud conflict versions of the file into `automergeDoc`.
    var conflictResolver: DocumentConflictResolving = DocumentConflictResolver()

    /// Writes only the changes since the previous save (see `IncrementalDocumentEncoder`).
    private var encoder: IncrementalDocumentEncoder?

    /// The error that made the last `open` fail, so the caller can tell the user why.
    private(set) var lastError: Error?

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
        guard let doc = automergeDoc else { throw KeepDocumentError.notLoaded }
        let encoder = self.encoder ?? IncrementalDocumentEncoder(document: doc, persistedData: nil)
        self.encoder = encoder
        return encoder.contents() as NSData
    }

    /// Saves the document, but never brings back a file that was deleted while it was open.
    ///
    /// Autosave would otherwise recreate the file.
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
        Logger.shared.info("KeepDocument.load(fromContents:) called — state: \(documentState.rawValue), data type: \(type(of: contents)), automergeDoc present: \(automergeDoc != nil)")
        guard let data = contents as? Data else {
            Logger.shared.error("KeepDocument.load: contents is not Data — got \(type(of: contents))")
            throw KeepDocumentError.invalidData
        }
        Logger.shared.info("KeepDocument.load: parsing Automerge document from \(data.count) bytes")
        let incoming: Document
        do {
            incoming = try Document(data)
        } catch {
            throw KeepDocumentError.unreadable(error)
        }
        Logger.shared.info("KeepDocument.load: Document parsed successfully")

        if let existing = automergeDoc {
            // The document is already open: merging keeps local changes, where replacing would drop them.
            guard let changes = try DocumentChangeExtractor.merge(incoming, into: existing) else { return }

            // `updateChangeCount` must run on the main thread. It marks the merged result for saving.
            DispatchQueue.main.async { [weak self] in
                self?.updateChangeCount(.done)
            }
            Logger.shared.info("KeepDocument: merged external changes")
            onExternalChange?(changes)
        } else {
            automergeDoc = incoming
            encoder = IncrementalDocumentEncoder(document: incoming, persistedData: data)
            Logger.shared.info("KeepDocument: loaded document from disk (\(data.count) bytes)")
            onLoad?(incoming)
        }
    }

    override func handleError(_ error: Error, userInteractionPermitted: Bool) {
        Logger.shared.error("KeepDocument handleError — state: \(documentState.rawValue), error: \(error)")
        lastError = error
    }

    // MARK: - Helpers

    /// Injects a document so the next `open()` merges the file with `doc` instead of replacing it.
    ///
    /// Used when switching to a new file that already contains the current data.
    func inject(doc: Document) {
        automergeDoc = doc
        encoder = IncrementalDocumentEncoder(document: doc, persistedData: nil)
    }

    /// Merges unresolved iCloud conflict versions of the file into the live document.
    ///
    /// The document is marked dirty, so the merged result is saved over the current version.
    ///
    /// - Parameter notify: Whether to call `onExternalChange` after a merge. Pass `false` while the
    ///   owning store is still opening the document; it publishes the change itself once it is ready.
    /// - Returns: `true` when at least one conflict version was merged.
    @discardableResult
    func resolveConflictsIfNeeded(notify: Bool) -> Bool {
        guard let doc = automergeDoc else { return false }
        let headsBeforeMerge = doc.heads()
        do {
            guard try conflictResolver.resolveConflicts(of: fileURL, into: doc) else { return false }
        } catch {
            Logger.shared.error("KeepDocument: failed to resolve conflict versions: \(error)")
            return false
        }
        updateChangeCount(.done)
        Logger.shared.info("KeepDocument: merged conflict versions of '\(fileURL.lastPathComponent)'")
        if notify {
            let patches = doc.difference(from: headsBeforeMerge, to: doc.heads())
            onExternalChange?(DocumentChangeExtractor.changes(from: patches, in: doc))
        }
        return true
    }
}

// MARK: - Private Methods

private extension KeepDocument {
    @objc func documentStateChanged() {
        guard documentState.contains(.inConflict) else { return }
        resolveConflictsIfNeeded(notify: true)
    }

    /// Folds the appended change chunks into one full save while the app isn't in use.
    @objc func applicationDidEnterBackground() {
        guard let encoder, encoder.appendedChunkCount > 0, !documentState.contains(.closed) else { return }
        // A save here would bring back a shared file that was deleted while the app ran.
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        encoder.requestCompaction()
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
    case notLoaded
    case invalidData
    case unreadable(Error)
}
