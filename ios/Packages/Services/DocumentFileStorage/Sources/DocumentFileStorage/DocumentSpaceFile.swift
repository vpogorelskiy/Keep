import AutomergeStoreApi
import CoreUtilities
import Foundation
import StorageApi

/// A space file in another app's storage, reached through ``DocumentAccess``.
///
/// The conditional-write provider of `SpaceFile` over storage that has neither conditional nor atomic writes
/// (ADR 0086):
/// - A write first reads the document. When it changed, nothing is written and the store merges.
/// - Every write goes to a copy in the app's own storage first. The copy is offered for merging when the file
///   opens, so a change survives a failed or interrupted write and another app overwriting it.
/// - The storage can take many seconds, so saving only waits for that copy (``keepChanges()``).
///
/// A writer that gets in between the read and the write is still overwritten. Its device merges its own copy
/// back when it opens the file.
final class DocumentSpaceFile: @unchecked Sendable {
    // MARK: - Public Variables

    let url: URL
    weak var delegate: SpaceFileDelegate?

    var hasUnwrittenChanges: Bool {
        lock.withLock { state.keepsUnwrittenChanges }
    }

    /// Whether the file has been opened and not closed yet.
    var isOpen: Bool {
        lock.withLock { state.isOpen }
    }

    // MARK: - Constructors

    init(
        url: URL,
        access: DocumentAccess,
        workingCopies: WorkingCopyStore,
        timing: Timing = Timing()
    ) {
        self.url = url
        self.access = access
        self.workingCopies = workingCopies
        self.timing = timing
    }

    // MARK: - Public Methods

    /// Runs `action` once the file is closed, or right away when it isn't open.
    func afterClosing(_ action: @escaping () -> Void) {
        let runsNow = lock.withLock {
            guard state.isOpen else { return true }
            state.closeActions.append(action)
            return false
        }
        if runsNow {
            action()
        }
    }

    /// Reads a changed document ahead of ``recheck(knownVersion:)``, which then doesn't have to wait for the storage.
    ///
    /// The app holds back saves during a check, but not during this.
    func readAhead() async {
        await serial.run {
            guard isOpen, access.hasPersistedAccess(to: url) else { return }
            do {
                let metadata = try await access.metadata(of: url)
                guard !isSettled(metadata) else { return }
                let document = try await readDocument()
                lock.withLock { state.documentReadAhead = document }
            } catch {
                // The check meets the same problem and reports it.
                Logger.shared.info("[DocumentSpaceFile] can't read the document ahead: \(error)")
            }
        }
    }

    /// Asks for a write when the document has appended changes to fold into a compact file.
    func compactIfNeeded() {
        guard delegate?.spaceFileShouldCompactBeforeSuspending() == true else { return }
        setNeedsWrite()
    }

    // MARK: - Private Variables

    private let access: DocumentAccess
    private let workingCopies: WorkingCopyStore
    private let timing: Timing
    /// One read or write of the document at a time.
    private let serial = SerialAccess()
    /// Keeps a copy from being replaced by an older one. Taken before `lock`.
    private let keepLock = NSLock()
    private let lock = NSLock()
    private var state = State()

    // MARK: - Constants

    private enum Constants {
        static let maxReads = 3
        static let readsOfAnUnreadableDocument = 2
        /// Providers round modification dates, FAT cards to two seconds. A younger one doesn't prove that the
        /// document is unchanged.
        static let settledModificationAge: TimeInterval = 3
        /// A provider can miss a write that another app made past it, straight into the file. After this long the
        /// document is read even if its metadata says it is unchanged.
        static let settledMetadataLifetime: TimeInterval = 5 * 60
    }
}

extension DocumentSpaceFile {
    /// The clock and the pause before an unreadable document is read again.
    struct Timing: Sendable {
        var now: @Sendable () -> Date = { Date() }
        /// Long enough for another app to finish the write that was caught halfway.
        var unreadableRetryDelay: Duration = .seconds(1)
    }

    /// Metadata that proves the document unchanged until `expiry`.
    fileprivate struct SettledMetadata {
        let metadata: DocumentMetadata
        let expiry: Date
    }

    fileprivate struct ReadDocument {
        let contents: Data
        /// What the storage said when it was read; nil when it kept changing.
        let metadata: DocumentMetadata?
        /// Nil when it can't prove later that the document is unchanged.
        let settledMetadata: SettledMetadata?
    }

    /// Contents this device has kept, and a number that is higher for later ones.
    fileprivate struct KeptContents {
        let contents: Data
        let number: Int
    }

    private struct State {
        /// The document's bytes as last read or written, and a number that changes with them.
        var knownContents: Data?
        var revision = 0
        /// The revision the store has merged, or wrote itself.
        var mergedRevision = 0
        /// The metadata `knownContents` was read with; nil when it can't prove the document is unchanged.
        var settledMetadata: SettledMetadata?
        /// The bytes of a write that didn't finish: the document may hold only the start of them.
        var interruptedWrite: Data?
        var offeredCopy: Data?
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
            // Changes kept while the write ran are still due.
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

// MARK: - SpaceFile

extension DocumentSpaceFile: SpaceFile {
    func open() async throws -> SpaceFileVersion? {
        try await serial.run {
            try Task.checkCancellation()
            let remote = try await readDocument()
            try Task.checkCancellation()
            let kept = workingCopies.contents(for: url)
            do {
                try delegate?.spaceFileDidOpen(with: remote.contents)
                return didOpen(remote, offering: kept == remote.contents ? nil : kept)
            } catch {
                // An interrupted write of this device leaves the start of the kept copy. Anything else that can't
                // be read isn't ours to replace.
                guard let kept, remote.contents.isStart(of: kept) else { throw error }
                Logger.shared.warning("[DocumentSpaceFile] the document holds an interrupted write; using the kept copy")
                try delegate?.spaceFileDidOpen(with: kept)
                let version = didOpen(remote, offering: nil)
                lock.withLock {
                    state.interruptedWrite = kept
                    state.keepsUnwrittenChanges = true
                }
                return version
            }
        }
    }

    func keepChanges() throws -> Bool {
        _ = try keepContentsToWrite()
        return true
    }

    func write(expecting version: SpaceFileVersion?) async throws -> SpaceFileWriteResult {
        try await serial.run {
            let kept = try keepContentsToWrite()
            let remote = try await readDocument()
            if let mismatch = checkForChange(remote, expecting: version, writing: kept.contents) {
                return mismatch
            }
            return .written(try await replaceDocument(remote.contents, with: kept))
        }
    }

    func setNeedsWrite() {
        lock.withLock { state.needsWrite = true }
        delegate?.spaceFileNeedsWrite()
    }

    /// The kept copy, when it differs from the document that was opened.
    func conflictCopies() throws -> [SpaceFileConflictCopy] {
        guard let copy = lock.withLock({ state.offeredCopy }) else { return [] }
        return [SpaceFileConflictCopy(id: "kept", contents: copy, requiresSharedHistory: true)]
    }

    /// The next write replaces the kept copy.
    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {
        lock.withLock { state.offeredCopy = nil }
    }

    /// Also hands a changed document to the store for merging, and asks for a write that is still due.
    ///
    /// Does nothing while the document is being read or written: saves wait for a check, and a write finds a
    /// changed document itself.
    func recheck(knownVersion: SpaceFileVersion?) async -> SpaceFileRecheck {
        await serial.runIfIdle {
            guard access.hasPersistedAccess(to: url) else { return .lost(.accessDenied) }
            do {
                return try await receiveChanges()
            } catch DocumentAccessError.notFound {
                return .lost(.missing)
            } catch DocumentAccessError.accessDenied {
                return .lost(.accessDenied)
            } catch {
                Logger.shared.info("[DocumentSpaceFile] can't check the document now: \(error)")
                return .unchanged
            }
        } ?? .unchanged
    }

    /// Tries a write that is still due once, without the store's merge. The kept copy has what it can't write.
    func close() async {
        await serial.run {
            if lock.withLock({ state.keepsUnwrittenChanges || state.needsWrite }) {
                do {
                    let kept = try keepContentsToWrite()
                    let remote = try await readDocument()
                    if checkForChange(remote, expecting: nil, writing: kept.contents) == nil {
                        _ = try await replaceDocument(remote.contents, with: kept)
                    } else {
                        Logger.shared.info("[DocumentSpaceFile] the document changed before closing; keeping the changes here")
                    }
                } catch {
                    Logger.shared.error("[DocumentSpaceFile] writing on close failed: \(error)")
                }
            }
        }
        finishClosing()
    }

    func closeDiscardingChanges() async {
        finishClosing()
    }
}

// MARK: - Private Methods

private extension DocumentSpaceFile {
    /// Reads the document, again when it changed meanwhile: another app may be writing it.
    func readDocument() async throws -> ReadDocument {
        var before = try await access.metadata(of: url)
        for _ in 1..<Constants.maxReads {
            let contents = try await access.read(url)
            let after = try await access.metadata(of: url)
            if before == after {
                return ReadDocument(contents: contents, metadata: after, settledMetadata: settled(after))
            }
            before = after
        }
        return ReadDocument(contents: try await access.read(url), metadata: nil, settledMetadata: nil)
    }

    /// Returns the document read ahead if `metadata` still belongs to it, or reads it now. It is used once.
    func documentReadAhead(matching metadata: DocumentMetadata) async throws -> ReadDocument {
        let ahead = lock.withLock {
            defer { state.documentReadAhead = nil }
            return state.documentReadAhead
        }
        if let ahead, ahead.metadata == metadata { return ahead }
        return try await readDocument()
    }

    /// Whether `metadata` proves that the document is still the known one.
    func isSettled(_ metadata: DocumentMetadata) -> Bool {
        guard let settled = lock.withLock({ state.settledMetadata }) else { return false }
        return settled.metadata == metadata && timing.now() < settled.expiry
    }

    /// Returns `metadata` as a proof for later checks, or `nil` when the document was modified too recently.
    func settled(_ metadata: DocumentMetadata) -> SettledMetadata? {
        let now = timing.now()
        guard let modificationDate = metadata.modificationDate,
              now.timeIntervalSince(modificationDate) > Constants.settledModificationAge else { return nil }
        return SettledMetadata(metadata: metadata, expiry: now.addingTimeInterval(Constants.settledMetadataLifetime))
    }

    func didOpen(
        _ remote: ReadDocument,
        offering copy: Data?
    ) -> SpaceFileVersion {
        lock.withLock {
            state.setKnown(remote.contents, metadata: remote.settledMetadata)
            state.mergedRevision = state.revision
            state.offeredCopy = copy
            state.isOpen = true
            return state.version
        }
    }

    /// Returns the bytes to write, once this device has kept them.
    func keepContentsToWrite() throws -> KeptContents {
        guard let delegate else { throw DocumentOpenError.readFailed(description: "No delegate") }
        keepLock.lock()
        defer { keepLock.unlock() }
        let contents = try delegate.spaceFileContentsForWrite()
        do {
            try workingCopies.save(contents, for: url)
        } catch {
            Logger.shared.error("[DocumentSpaceFile] can't keep a copy of the changes: \(error)")
            lock.withLock {
                state.keepsUnwrittenChanges = false
                state.needsWrite = true
            }
            throw error
        }
        return lock.withLock {
            state.keepsUnwrittenChanges = true
            state.keptNumber += 1
            return KeptContents(contents: contents, number: state.keptNumber)
        }
    }

    /// Returns a mismatch when the document has contents the store hasn't merged, or `nil` when it can be replaced.
    func checkForChange(
        _ remote: ReadDocument,
        expecting version: SpaceFileVersion?,
        writing contents: Data
    ) -> SpaceFileWriteResult? {
        lock.withLock {
            // The start of our own bytes has nothing we don't.
            guard !remote.contents.isStart(of: contents), !state.isInterruptedWrite(remote.contents) else { return nil }
            state.setKnown(remote.contents, metadata: remote.settledMetadata)
            guard version != state.version, state.mergedRevision != state.revision else { return nil }
            return .versionMismatch(contents: remote.contents, version: state.version)
        }
    }

    func replaceDocument(
        _ current: Data,
        with kept: KeptContents
    ) async throws -> SpaceFileVersion {
        if kept.contents != current {
            lock.withLock { state.interruptedWrite = kept.contents }
            try await access.write(kept.contents, to: url)
        }
        return lock.withLock {
            state.finishWrite(of: kept)
            return state.version
        }
    }

    func receiveChanges() async throws -> SpaceFileRecheck {
        let metadata = try await access.metadata(of: url)
        if isSettled(metadata) {
            askForDueWrite()
            return .unchanged
        }
        var failure: Error?
        for attempt in 1...Constants.readsOfAnUnreadableDocument {
            let remote = attempt == 1 ? try await documentReadAhead(matching: metadata) : try await readDocument()
            if lock.withLock({ remote.contents == state.knownContents && state.mergedRevision == state.revision }) {
                lock.withLock { state.settledMetadata = remote.settledMetadata }
                askForDueWrite()
                return .unchanged
            }
            if lock.withLock({ state.isInterruptedWrite(remote.contents) }) {
                askForDueWrite()
                return .unchanged
            }
            do {
                try delegate?.spaceFileDidReceiveRemoteContents(remote.contents)
                lock.withLock {
                    state.setKnown(remote.contents, metadata: remote.settledMetadata)
                    state.mergedRevision = state.revision
                }
                return .unchanged
            } catch {
                Logger.shared.warning("[DocumentSpaceFile] the changed document can't be read (\(attempt)): \(error)")
                failure = error
            }
            if attempt < Constants.readsOfAnUnreadableDocument {
                try await Task.sleep(for: timing.unreadableRetryDelay)
            }
        }
        return .lost(failure as? DocumentOpenError ?? .unreadable(description: String(describing: failure)))
    }

    func askForDueWrite() {
        guard lock.withLock({ state.keepsUnwrittenChanges || state.needsWrite }) else { return }
        delegate?.spaceFileNeedsWrite()
    }

    func finishClosing() {
        let actions = lock.withLock {
            state.isOpen = false
            defer { state.closeActions = [] }
            return state.closeActions
        }
        actions.forEach { $0() }
    }
}

private extension Data {
    /// Whether `other` begins with these bytes and has more.
    func isStart(of other: Data) -> Bool {
        count < other.count && other.prefix(count) == self
    }
}
