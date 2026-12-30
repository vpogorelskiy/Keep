import AutomergeStoreApi
import Foundation

extension DocumentSpaceFile {
    /// Metadata that proves the document unchanged until `expiry`.
    struct SettledMetadata {
        let metadata: DocumentMetadata
        let expiry: Date
    }

    struct ReadDocument {
        let contents: Data
        /// What the storage said when it was read; nil when it kept changing.
        let metadata: DocumentMetadata?
        /// Nil when it can't prove later that the document is unchanged.
        let settledMetadata: SettledMetadata?
    }

    /// Contents this device has kept, and a number that is higher for later ones.
    struct KeptContents {
        let contents: Data
        let number: Int
    }

    /// The copy found when the file opened, until the store has merged it.
    enum EarlierCopy: Equatable {
        case none
        case offered(Data)
        case unreadable(description: String)
    }

    /// What the file knows about the document and the copy on this device. Used under the file's lock.
    struct State {
        /// The document's bytes as last read or written, and a number that changes with them.
        var knownContents: Data?
        var revision = 0
        /// The revision the store has merged, or wrote itself.
        var mergedRevision = 0
        /// The metadata `knownContents` was read with; nil when it can't prove the document is unchanged.
        var settledMetadata: SettledMetadata?
        /// The bytes of a write that didn't finish: the document may hold only the start of them.
        var interruptedWrite: Data?
        var earlierCopy = EarlierCopy.none
        var documentReadAhead: ReadDocument?
        var keptNumber = 0
        var keepsUnwrittenChanges = false
        var needsWrite = false
        var isOpen = false
        var closeActions: [() -> Void] = []

        var version: SpaceFileVersion { SpaceFileVersion(String(revision)) }

        mutating func setKnown(
            _ contents: Data,
            metadata: SettledMetadata?
        ) {
            settledMetadata = metadata
            guard contents != knownContents else { return }
            knownContents = contents
            revision += 1
        }

        mutating func finishWrite(of kept: KeptContents) {
            // Read again on the next check: another app may have written right after this write.
            setKnown(kept.contents, metadata: nil)
            mergedRevision = revision
            interruptedWrite = nil
            documentReadAhead = nil
            // Changes made while the write ran are still due.
            guard kept.number == keptNumber else { return }
            keepsUnwrittenChanges = false
            needsWrite = false
        }

        /// Whether `remote` is only what an interrupted write of this device left.
        func isInterruptedWrite(_ remote: Data) -> Bool {
            interruptedWrite.map { remote.isStart(of: $0) } ?? false
        }
    }
}

extension Data {
    /// Whether `other` begins with these bytes and has more.
    func isStart(of other: Data) -> Bool {
        count < other.count && other.prefix(count) == self
    }
}
