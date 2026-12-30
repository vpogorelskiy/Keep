import Automerge
import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// The space document in memory: the Automerge document of one opened file, and the bytes last
/// written to that file. Byte-level merges happen here, so storage providers only move bytes
/// (ADR 0073). Platform-neutral: Foundation and Automerge only.
final class SpaceDocument {
    // MARK: - Public Variables

    let automerge: Document

    /// Appended change chunks since the last full save (see `IncrementalDocumentEncoder`).
    var appendedChunkCount: Int {
        encoder.appendedChunkCount
    }

    // MARK: - Constructors

    /// A document read from a file's bytes; the next write appends to them.
    /// - Throws: `DocumentOpenError.unreadable` when the bytes aren't an Automerge document.
    init(contents: Data) throws {
        automerge = try Self.parse(contents)
        encoder = IncrementalDocumentEncoder(document: automerge, persistedData: contents)
    }

    /// A document already in memory, about to be written to a file it wasn't read from; the first
    /// write is a full save.
    init(document: Document) {
        automerge = document
        encoder = IncrementalDocumentEncoder(document: document, persistedData: nil)
    }

    // MARK: - Public Methods

    /// Whether `contents` is an Automerge document.
    /// - Throws: `DocumentOpenError.unreadable` when it isn't.
    static func validate(_ contents: Data) throws {
        _ = try parse(contents)
    }

    /// Reads a file's bytes.
    ///
    /// No bytes are what an interrupted write leaves, never a space. Automerge reads them as a new document, which
    /// would open as an empty space and be written over the real one.
    /// - Throws: `DocumentOpenError.unreadable` when the bytes aren't an Automerge document.
    static func parse(_ contents: Data) throws -> Document {
        guard !contents.isEmpty else { throw DocumentOpenError.unreadable(description: "The file is empty") }
        do {
            return try Document(contents)
        } catch {
            throw DocumentOpenError.unreadable(description: String(describing: error))
        }
    }

    /// Merges another version of the file (another device's edits).
    /// - Throws: `DocumentOpenError.unreadable` when the bytes aren't an Automerge document.
    func applyRemoteContents(_ contents: Data) throws -> RemoteMerge {
        let remote = try Self.parse(contents)
        let changes = try DocumentChangeExtractor.merge(remote, into: automerge)
        return RemoteMerge(changes: changes, remoteLacksChanges: automerge.heads() != remote.heads())
    }

    /// Merges every conflict copy, or none: all copies are parsed before the first merge.
    ///
    /// A copy that requires shared history and has none belongs to another space, and is left out.
    /// - Throws: `DocumentOpenError.unreadable` when a copy isn't an Automerge document.
    func mergeConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {
        let documents = try copies.map { (copy: $0, document: try Self.parse($0.contents)) }
        for (copy, document) in documents {
            if copy.requiresSharedHistory, !sharesHistory(with: document) {
                Logger.shared.error("[SpaceDocument] the kept copy belongs to another space than the file; not merged")
                continue
            }
            try automerge.merge(other: document)
        }
    }

    /// The entities changed since `heads`.
    func changes(since heads: Set<ChangeHash>) -> DocumentChanges {
        let patches = automerge.difference(from: heads, to: automerge.heads())
        return DocumentChangeExtractor.changes(from: patches, in: automerge)
    }

    /// The bytes to write: the previous contents plus the new changes, or a full save.
    func contentsForWrite() -> Data {
        encoder.contents()
    }

    /// Makes the next `contentsForWrite()` a full save, e.g. before the app goes to the background.
    func requestCompaction() {
        encoder.requestCompaction()
    }

    // MARK: - Private Variables

    private let encoder: IncrementalDocumentEncoder
}

// MARK: - Private Methods

private extension SpaceDocument {
    func sharesHistory(with other: Document) -> Bool {
        other.getHistory().contains { automerge.change(hash: $0) != nil }
    }
}

// MARK: - RemoteMerge

/// What merging another version of the file did.
struct RemoteMerge: Equatable {
    /// The entities the merge changed, or nil when it brought in nothing.
    let changes: DocumentChanges?
    /// Whether the document has changes the other version doesn't, so the file has to be written.
    let remoteLacksChanges: Bool
}
