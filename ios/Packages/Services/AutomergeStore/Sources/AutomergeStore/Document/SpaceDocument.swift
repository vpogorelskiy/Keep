import Automerge
import Foundation
import StorageApi

/// The space document in memory: the Automerge document of one opened file, and the bytes last
/// written to that file. Byte-level merges happen here, so storage providers only move bytes
/// (ADR 0067). Platform-neutral: Foundation and Automerge only.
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

    /// Merges another version of the file (another device's edits).
    /// - Returns: the entities the merge changed, or nil when it brought in nothing.
    /// - Throws: `DocumentOpenError.unreadable` when the bytes aren't an Automerge document.
    func applyRemoteContents(_ contents: Data) throws -> DocumentChanges? {
        try DocumentChangeExtractor.merge(try Self.parse(contents), into: automerge)
    }

    /// Merges every conflict copy, or none: all copies are parsed before the first merge.
    /// - Throws: `DocumentOpenError.unreadable` when a copy isn't an Automerge document.
    func mergeConflictCopies(_ copies: [Data]) throws {
        let documents = try copies.map(Self.parse)
        for document in documents {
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
    static func parse(_ contents: Data) throws -> Document {
        do {
            return try Document(contents)
        } catch {
            throw DocumentOpenError.unreadable(description: String(describing: error))
        }
    }
}
