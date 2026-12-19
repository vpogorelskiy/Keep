import Automerge
import CoreUtilities
import Foundation
import StorageApi

// MARK: - Dependencies

struct CloudSharingDependencies {
    let lifecycle: KeepDocumentLifecycleManaging
    let fileManager: DocumentFileManaging
    let fileAccessor: DocumentFileAccessing
    let bookmarks: BookmarkStoring
}

// MARK: - Protocol

protocol CloudSharingCoordinating {
    func configureSharedFile(
        folderURL: URL,
        fileName: String,
        context: DocumentContext,
        deps: CloudSharingDependencies
    ) async throws -> DocumentContext

    func configureSharedFile(
        destinationURL: URL,
        context: DocumentContext,
        deps: CloudSharingDependencies
    ) async throws -> DocumentContext

    func openExistingSharedFile(
        url: URL,
        deps: CloudSharingDependencies,
        onDownloading: @escaping () -> Void
    ) async throws -> DocumentContext

    func disableSharing(
        localURL: URL,
        context: DocumentContext,
        deps: CloudSharingDependencies
    ) async throws -> DocumentContext

    func resetToNewDocument(
        localURL: URL,
        deps: CloudSharingDependencies
    ) async throws -> DocumentContext
}

// MARK: - Implementation

final class CloudSharingCoordinator {}

// MARK: - CloudSharingCoordinating

extension CloudSharingCoordinator: CloudSharingCoordinating {
    func configureSharedFile(
        folderURL: URL,
        fileName: String,
        context: DocumentContext,
        deps: CloudSharingDependencies
    ) async throws -> DocumentContext {
        let sanitizedFileName = AutomergeDocumentFileNaming.sanitizedDocumentFileName(preferred: fileName)
        let destinationURL = folderURL.appendingPathComponent(sanitizedFileName, isDirectory: false)

        let accessStarted = folderURL.startAccessingSecurityScopedResource()
        defer { if accessStarted { folderURL.stopAccessingSecurityScopedResource() } }

        let data = try context.automergeDoc.save()
        try data.write(to: destinationURL, options: .atomic)
        try deps.bookmarks.saveBookmark(for: destinationURL)

        var newContext = try await deps.lifecycle.switch(
            to: destinationURL,
            injecting: context.automergeDoc,
            existing: context
        )
        newContext.scopedAccess = SecurityScopedAccess(url: destinationURL)

        Logger.shared.info("Configured iCloud shared file: \(destinationURL.path)")
        return newContext
    }

    func configureSharedFile(
        destinationURL: URL,
        context: DocumentContext,
        deps: CloudSharingDependencies
    ) async throws -> DocumentContext {
        let accessStarted = destinationURL.startAccessingSecurityScopedResource()
        try deps.bookmarks.saveBookmark(for: destinationURL)
        if accessStarted { destinationURL.stopAccessingSecurityScopedResource() }

        var newContext = try await deps.lifecycle.switch(
            to: destinationURL,
            injecting: context.automergeDoc,
            existing: context
        )
        newContext.scopedAccess = SecurityScopedAccess(url: destinationURL)

        Logger.shared.info("Configured iCloud shared file: \(destinationURL.path)")
        return newContext
    }

    func openExistingSharedFile(
        url: URL,
        deps: CloudSharingDependencies,
        onDownloading: @escaping () -> Void
    ) async throws -> DocumentContext {
        let access = try await deps.fileAccessor.prepare(url: url, isShared: true, onDownloading: onDownloading)
        var newContext = try await deps.lifecycle.openFresh(at: url)
        newContext.scopedAccess = access

        do {
            try deps.bookmarks.saveBookmark(for: url)
        } catch {
            await deps.lifecycle.close(newContext)
            throw error
        }

        Logger.shared.info("Opened existing shared file: \(url.path)")
        return newContext
    }

    func disableSharing(
        localURL: URL,
        context: DocumentContext,
        deps: CloudSharingDependencies
    ) async throws -> DocumentContext {
        deps.bookmarks.clearBookmark()
        await deps.lifecycle.close(context)

        // The local file is stale while the document lives in the shared file; writing it first makes
        // the next open read the current state.
        let data = try context.automergeDoc.save()
        try data.write(to: localURL, options: .atomic)

        let newContext = try await deps.lifecycle.switch(
            to: localURL,
            injecting: context.automergeDoc,
            existing: nil
        )

        Logger.shared.info("Disabled iCloud sharing; reverted to local sandbox: \(localURL.path)")
        return newContext
    }

    func resetToNewDocument(localURL: URL, deps: CloudSharingDependencies) async throws -> DocumentContext {
        deps.bookmarks.clearBookmark()
        let newDoc = DocumentSchema.makeEmptyDocument()

        let data = try newDoc.save()
        try data.write(to: localURL, options: .atomic)

        let newContext = try await deps.lifecycle.switch(
            to: localURL,
            injecting: newDoc,
            existing: nil
        )

        Logger.shared.info("Reset to new empty Automerge document at: \(localURL.path)")
        return newContext
    }
}
