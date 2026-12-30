import Automerge
import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// Opens, switches and closes space files for the store, whatever provider they come from.
final class DocumentLifecycle {
    // MARK: - Constructors

    /// - Parameters:
    ///   - onExternalChange: called with what a merge of another device's version brought in.
    ///   - onNeedsWrite: called when an open file asks for a write.
    ///   - onCopiesUnreadable: called when a file's conflict copies couldn't be read or merged.
    init(
        onExternalChange: @escaping (DocumentChanges) -> Void,
        onNeedsWrite: @escaping (DocumentSession) -> Void,
        onCopiesUnreadable: @escaping (Error) -> Void
    ) {
        self.onExternalChange = onExternalChange
        self.onNeedsWrite = onNeedsWrite
        self.onCopiesUnreadable = onCopiesUnreadable
    }

    // MARK: - Public Methods

    /// Opens `file` and reads its document. Never writes to the file. Cancelling the calling task
    /// cancels the open.
    /// - Throws: `DocumentOpenError` when the open fails.
    func open(_ file: SpaceFile) async throws -> DocumentContext {
        let session = makeSession(file: file, document: nil)
        Logger.shared.info("DocumentLifecycle: opening '\(file.url.lastPathComponent)'")
        let version = try await file.open()
        guard let document = session.document else {
            Logger.shared.error("DocumentLifecycle: '\(file.url.lastPathComponent)' opened without contents")
            throw DocumentOpenError.readFailed(description: "The file opened without contents")
        }
        session.version = version
        Logger.shared.info("DocumentLifecycle: document opened at '\(file.url.lastPathComponent)'")
        return DocumentContext(session: session, document: document)
    }

    /// Opens `file` with `document` injected, so the file's contents merge into it (a silent
    /// self-merge when the file was written from it), then closes `existing`.
    /// The open isn't cancelled with the calling task: a switch, once started, finishes.
    /// - Throws: `AutomergeStoreError.openFailed` when the open fails.
    func `switch`(
        to file: SpaceFile,
        injecting document: Document,
        existing: DocumentContext?
    ) async throws -> DocumentContext {
        let injected = SpaceDocument(document: document)
        let session = makeSession(file: file, document: injected)
        let version: SpaceFileVersion?
        do {
            version = try await Task { try await file.open() }.value
        } catch {
            Logger.shared.error("DocumentLifecycle: switching to '\(file.url.lastPathComponent)' failed: \(error)")
            throw AutomergeStoreError.openFailed
        }
        session.version = version
        if let existing {
            // The task keeps `existing`, and with it the file's access, alive until the close (which
            // writes pending changes) has finished.
            Task { await close(existing) }
        }
        return DocumentContext(session: session, document: injected)
    }

    /// Closes the context's file, writing pending changes first.
    func close(_ context: DocumentContext) async {
        // Unlike the write on close, these merge a file that another device changed.
        await context.session.backgroundWrites.finish()
        await context.file.close()
    }

    /// Closes the context's file without writing, for a file that is gone or broken.
    func closeDiscardingChanges(_ context: DocumentContext) async {
        context.session.backgroundWrites.cancel()
        await context.file.closeDiscardingChanges()
    }

    /// Merges the file's conflict copies into the context's document without calling
    /// `onExternalChange`. Returns true when they brought in something new.
    func resolveConflicts(in context: DocumentContext) -> Bool {
        context.session.resolveConflictCopies(notify: false)
    }

    // MARK: - Private Variables

    private let onExternalChange: (DocumentChanges) -> Void
    private let onNeedsWrite: (DocumentSession) -> Void
    private let onCopiesUnreadable: (Error) -> Void
}

// MARK: - Private Methods

private extension DocumentLifecycle {
    func makeSession(
        file: SpaceFile,
        document: SpaceDocument?
    ) -> DocumentSession {
        DocumentSession(
            file: file,
            document: document,
            onExternalChange: onExternalChange,
            onNeedsWrite: onNeedsWrite,
            onCopiesUnreadable: onCopiesUnreadable
        )
    }
}
