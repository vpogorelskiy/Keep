import Automerge
import CoreUtilities
import Foundation

// MARK: - Protocol

protocol LocalMigrating {
    /// Moves the shared document into the local sandbox when the user chooses local storage.
    ///
    /// Reads the shared file, waiting for iCloud to download it if needed, writes its content to
    /// `localURL` and opens it there. Only then does it close the current document and clear the
    /// bookmark.
    ///
    /// Nothing is written when the shared file can't be read. The error is thrown and the bookmark is
    /// kept, so the migration runs again on the next attempt. An existing local file is kept as a
    /// backup before it is replaced.
    func migrateToLocal(
        from sharedURL: URL,
        localURL: URL,
        currentContext: DocumentContext?,
        deps: CloudSharingDependencies,
        onDownloading: @escaping () -> Void
    ) async throws -> DocumentContext
}

// MARK: - Implementation

final class LocalMigrationService {}

// MARK: - LocalMigrating

extension LocalMigrationService: LocalMigrating {
    func migrateToLocal(
        from sharedURL: URL,
        localURL: URL,
        currentContext: DocumentContext?,
        deps: CloudSharingDependencies,
        onDownloading: @escaping () -> Void
    ) async throws -> DocumentContext {
        let sharedDoc = try await readSharedDocument(
            at: sharedURL,
            currentContext: currentContext,
            deps: deps,
            onDownloading: onDownloading
        )

        try deps.fileManager.replaceKeepingBackup(at: localURL, with: try sharedDoc.save())

        let context = try await deps.lifecycle.switch(
            to: localURL,
            injecting: sharedDoc,
            existing: currentContext
        )
        deps.bookmarks.clearBookmark()

        Logger.shared.info("Migrated to local sandbox at \(localURL.path)")
        return context
    }
}

// MARK: - Private Methods

private extension LocalMigrationService {
    /// Returns the shared document's content.
    ///
    /// That is the open document when it is the shared file, otherwise the file read through
    /// `UIDocument`, coordinated and after iCloud has downloaded it.
    func readSharedDocument(
        at sharedURL: URL,
        currentContext: DocumentContext?,
        deps: CloudSharingDependencies,
        onDownloading: @escaping () -> Void
    ) async throws -> Document {
        if let currentContext, currentContext.fileURL.standardizedFileURL == sharedURL.standardizedFileURL {
            return currentContext.automergeDoc
        }
        let access = try await deps.fileAccessor.prepare(url: sharedURL, isShared: true, onDownloading: onDownloading)
        var shared = try await deps.lifecycle.openFresh(at: sharedURL)
        shared.scopedAccess = access
        await deps.lifecycle.close(shared)
        Logger.shared.info("Loaded the shared document for migration from \(sharedURL.lastPathComponent)")
        return shared.automergeDoc
    }
}
