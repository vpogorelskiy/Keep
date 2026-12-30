import Automerge
import Foundation

/// Produces the file contents of an Automerge document without re-serializing all of it on every
/// save.
///
/// A full `Document.save()` costs time proportional to the document (~80 ms at 5k transactions).
/// Automerge also loads a full save followed by any number of change chunks, so each save appends
/// only the changes made since the previous write (`encodeChangesSince(heads:)`) to the bytes
/// already written. The heads of the last write are tracked here rather than relying on
/// `encodeNewChanges()`, whose marker any other `save()` of the document would reset. Every so
/// often the chunks are folded into a fresh full save (compaction) so the file doesn't keep growing.
/// Safe to call from any thread: a save keeps the contents while a write of earlier ones still runs.
final class IncrementalDocumentEncoder {

    private enum Constants {
        static let maxAppendedChunks = 100
        /// Appended bytes may grow to this multiple of the last full save before compacting.
        static let maxAppendedRatio = 0.5
        /// Below this many appended bytes the ratio is ignored, so small documents don't compact
        /// on every save.
        static let minAppendedBytesToCompact = 64 * 1_024
    }

    // MARK: - Constructors

    /// - Parameters:
    ///   - document: The live document.
    ///   - persistedData: The bytes `document` was loaded from, or `nil` when unknown. The first write
    ///     then does a full save.
    init(document: Document, persistedData: Data?) {
        self.document = document
        self.persistedData = persistedData
        self.persistedHeads = persistedData == nil ? [] : document.heads()
        self.baseSize = persistedData?.count ?? 0
    }

    // MARK: - Public Variables

    var appendedChunkCount: Int {
        lock.withLock { chunkCount }
    }

    // MARK: - Public Methods

    /// Returns the bytes to write: the previous contents plus the new changes, or a full save when
    /// compaction is due.
    func contents() -> Data {
        lock.withLock { nextContents() }
    }

    /// Makes the next `contents()` a full save, for example before the app goes to the background.
    func requestCompaction() {
        lock.withLock { compactionRequested = true }
    }

    // MARK: - Private Variables

    private let document: Document
    private let lock = NSLock()
    private var chunkCount = 0
    private var persistedData: Data?
    private var persistedHeads: Set<ChangeHash>
    private var baseSize: Int
    private var compactionRequested = false
}

// MARK: - Private Methods

private extension IncrementalDocumentEncoder {
    func nextContents() -> Data {
        guard let persistedData, !needsCompaction else { return compact() }
        let heads = document.heads()
        guard heads != persistedHeads else { return persistedData }
        guard let chunk = try? document.encodeChangesSince(heads: persistedHeads) else { return compact() }
        let appended = persistedData + chunk
        self.persistedData = appended
        persistedHeads = heads
        chunkCount += 1
        return appended
    }

    var needsCompaction: Bool {
        guard !compactionRequested, chunkCount < Constants.maxAppendedChunks else { return true }
        let appendedBytes = (persistedData?.count ?? 0) - baseSize
        return appendedBytes > max(Constants.minAppendedBytesToCompact, Int(Double(baseSize) * Constants.maxAppendedRatio))
    }

    func compact() -> Data {
        // `save()` commits pending operations, so read the heads after it.
        let data = document.save()
        persistedData = data
        persistedHeads = document.heads()
        baseSize = data.count
        chunkCount = 0
        compactionRequested = false
        return data
    }
}
