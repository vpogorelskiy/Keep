import Automerge
import CoreUtilities
import Foundation
import StorageApi

// MARK: - Protocol

/// Opens, switches and closes the `KeepDocument` of a ``DocumentContext``.
///
/// Every method is `@MainActor`: the `UIDocument` open, save and close APIs use `NSFileCoordinator`
/// internally, which stalls off the main thread.
@MainActor
protocol KeepDocumentLifecycleManaging {
    /// Opens the `KeepDocument` at `url`, which must exist.
    ///
    /// Never writes to the file.
    ///
    /// - Returns: A fully wired context.
    /// - Throws: `DocumentOpenError` when the open fails.
    func open(at url: URL) async throws -> DocumentContext

    /// Opens a fresh `KeepDocument` without an injected document.
    ///
    /// Used when loading an existing shared file, so that `load(fromContents:ofType:)` fires with the
    /// file's content. Never writes to the file.
    ///
    /// - Throws: `DocumentOpenError` when the open fails.
    func openFresh(at url: URL) async throws -> DocumentContext

    /// Switches to a `KeepDocument` at `url`, injecting `doc` for a silent merge with itself.
    func `switch`(to url: URL, injecting doc: Document, existing: DocumentContext?) async throws -> DocumentContext

    /// Closes the `KeepDocument` of a context, which saves pending changes.
    func close(_ context: DocumentContext) async

    /// Closes the `KeepDocument` without saving, for a file that is gone or broken.
    ///
    /// A save on close would recreate or overwrite it.
    func closeDiscardingChanges(_ context: DocumentContext) async

    /// Merges unresolved iCloud conflict versions into the context's document without calling the
    /// external-change callback.
    ///
    /// - Returns: `true` when anything was merged.
    func resolveConflicts(in context: DocumentContext) -> Bool
}

// MARK: - Implementation

final class KeepDocumentLifecycleManager {

    // MARK: - Constructors

    init(
        conflictResolver: DocumentConflictResolving = DocumentConflictResolver(),
        onExternalChange: @escaping (DocumentChanges) -> Void
    ) {
        self.conflictResolver = conflictResolver
        self.onExternalChange = onExternalChange
    }

    // MARK: - Private Variables

    private let conflictResolver: DocumentConflictResolving
    private let onExternalChange: (DocumentChanges) -> Void
}

// MARK: - KeepDocumentLifecycleManaging

@MainActor
extension KeepDocumentLifecycleManager: KeepDocumentLifecycleManaging {
    func open(at url: URL) async throws -> DocumentContext {
        let fileExists = FileManager.default.fileExists(atPath: url.path)
        Logger.shared.info("KeepDocumentLifecycleManager: opening '\(url.lastPathComponent)' (exists: \(fileExists), size: \(fileSizeString(at: url)))")
        let keepDoc = makeKeepDocument(at: url)
        Logger.shared.info("KeepDocumentLifecycleManager: calling UIDocument.open on '\(url.lastPathComponent)' — doc state before open: \(keepDoc.documentState.rawValue)")
        let success = try await openCancellably(keepDoc)
        Logger.shared.info("KeepDocumentLifecycleManager: UIDocument.open completed — success: \(success), automergeDoc: \(keepDoc.automergeDoc != nil ? "present" : "nil")")

        guard success, let loadedDoc = keepDoc.automergeDoc else {
            Logger.shared.error("KeepDocumentLifecycleManager: open failed at '\(url.lastPathComponent)' (success: \(success), automergeDoc nil: \(keepDoc.automergeDoc == nil), error: \(String(describing: keepDoc.lastError)))")
            throw Self.openError(from: keepDoc.lastError)
        }

        Logger.shared.info("KeepDocumentLifecycleManager: document opened successfully at '\(url.lastPathComponent)'")
        return DocumentContext(
            keepDocument: keepDoc,
            automergeDoc: loadedDoc,
            fileURL: url
        )
    }

    func openFresh(at url: URL) async throws -> DocumentContext {
        let fileExists = FileManager.default.fileExists(atPath: url.path)
        Logger.shared.info("KeepDocumentLifecycleManager: openFresh '\(url.lastPathComponent)' (exists: \(fileExists))")
        let keepDoc = makeKeepDocument(at: url)
        let opened = try await openCancellably(keepDoc)
        Logger.shared.info("KeepDocumentLifecycleManager: openFresh UIDocument.open completed — success: \(opened), automergeDoc: \(keepDoc.automergeDoc != nil ? "present" : "nil")")

        guard opened, let loadedDoc = keepDoc.automergeDoc else {
            Logger.shared.error("KeepDocumentLifecycleManager: openFresh failed at '\(url.lastPathComponent)', error: \(String(describing: keepDoc.lastError))")
            throw Self.openError(from: keepDoc.lastError)
        }

        return DocumentContext(
            keepDocument: keepDoc,
            automergeDoc: loadedDoc,
            fileURL: url
        )
    }

    func `switch`(to url: URL, injecting doc: Document, existing: DocumentContext?) async throws -> DocumentContext {
        let newKeepDoc = makeKeepDocument(at: url)
        newKeepDoc.inject(doc: doc)

        let success = await withCheckedContinuation { cont in
            newKeepDoc.open { cont.resume(returning: $0) }
        }
        guard success else { throw AutomergeStoreError.openFailed }

        // The completion captures `existing`, which keeps it and its security-scoped access alive until
        // the close, which saves pending changes, has finished.
        existing?.keepDocument.close { _ in _ = existing }

        return DocumentContext(
            keepDocument: newKeepDoc,
            automergeDoc: doc,
            fileURL: url
        )
    }

    func close(_ context: DocumentContext) async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            context.keepDocument.close { _ in
                _ = context
                cont.resume()
            }
        }
    }

    func closeDiscardingChanges(_ context: DocumentContext) async {
        context.keepDocument.updateChangeCount(.cleared)
        // A document that failed to reload has closed itself, and closing it again never completes.
        guard !context.keepDocument.documentState.contains(.closed) else { return }
        await close(context)
    }

    func resolveConflicts(in context: DocumentContext) -> Bool {
        context.keepDocument.resolveConflictsIfNeeded(notify: false)
    }
}

// MARK: - Private Methods

private extension KeepDocumentLifecycleManager {
    static func openError(from error: Error?) -> DocumentOpenError {
        switch error {
        case KeepDocumentError.unreadable(let underlying)?:
            return .unreadable(description: String(describing: underlying))
        case KeepDocumentError.invalidData?:
            return .unreadable(description: "not a data file")
        case let error?:
            return DocumentFileAccessor.openError(from: error)
        case nil:
            return .readFailed(description: "UIDocument.open failed without an error")
        }
    }

    func makeKeepDocument(at url: URL) -> KeepDocument {
        let doc = KeepDocument(fileURL: url)
        doc.conflictResolver = conflictResolver
        doc.onExternalChange = onExternalChange
        return doc
    }

    /// Opens `keepDoc` in a way that can be cancelled.
    ///
    /// `UIDocument.open` can't be cancelled, and its coordinated read may wait a long time for iCloud.
    /// On cancellation this returns at once with `DocumentOpenError.cancelled`, and the document is
    /// closed when its open finishes.
    @MainActor
    func openCancellably(_ keepDoc: KeepDocument) async throws -> Bool {
        let race = OpenRace()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, Error>) in
                guard race.start(continuation) else { return }
                keepDoc.open { success in
                    Logger.shared.info("KeepDocumentLifecycleManager: UIDocument.open completion handler fired — result: \(success)")
                    if !race.finish(returning: success), success {
                        keepDoc.close(completionHandler: nil)
                    }
                }
            }
        } onCancel: {
            race.cancel()
        }
    }

    func fileSizeString(at url: URL) -> String {
        guard let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int else {
            return "unknown"
        }
        return "\(size)B"
    }
}

// MARK: - OpenRace

/// Resumes an open's continuation exactly once.
///
/// It resumes with the open's result, or with `.cancelled` when the task is cancelled first.
private final class OpenRace: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Bool, Error>?
    private var isDone = false

    /// Returns `false`, after resuming with `.cancelled`, when the task was already cancelled.
    func start(_ continuation: CheckedContinuation<Bool, Error>) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !isDone else {
            continuation.resume(throwing: DocumentOpenError.cancelled)
            return false
        }
        self.continuation = continuation
        return true
    }

    /// Returns `false` when the open was cancelled before it finished.
    func finish(returning success: Bool) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !isDone else { return false }
        isDone = true
        continuation?.resume(returning: success)
        continuation = nil
        return true
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        guard !isDone else { return }
        isDone = true
        continuation?.resume(throwing: DocumentOpenError.cancelled)
        continuation = nil
    }
}
