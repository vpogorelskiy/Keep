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

    /// Whether there is a kept copy the store hasn't merged: it was offered only, or couldn't be read or merged.
    var hasUnmergedCopy: Bool {
        lock.withLock { state.earlierCopy != .none }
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
    /// Keeps a copy from being replaced by an older one, and in step with the state. Taken before `lock`.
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
}

// MARK: - SpaceFile

extension DocumentSpaceFile: SpaceFile {
    func open() async throws -> SpaceFileVersion? {
        try await serial.run {
            try Task.checkCancellation()
            let remote = try await readDocument()
            try Task.checkCancellation()
            let copy = earlierCopy(besides: remote.contents)
            do {
                try delegate?.spaceFileDidOpen(with: remote.contents)
                return didOpen(remote, leaving: copy)
            } catch {
                // An interrupted write of this device leaves the start of what it wrote. Anything else that can't
                // be read isn't ours to replace.
                guard case .offered(let kept) = copy,
                      let interrupted = interruptedWrite(thatLeft: remote.contents, keeping: kept) else { throw error }
                Logger.shared.warning("[DocumentSpaceFile] the document holds an interrupted write; using the kept copy")
                try delegate?.spaceFileDidOpen(with: kept)
                let version = didOpen(remote, leaving: .none)
                lock.withLock {
                    state.interruptedWrite = interrupted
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
        let copy = lock.withLock { state.earlierCopy }
        return switch copy {
        case .none: []
        case .offered(let contents): [SpaceFileConflictCopy(id: "kept", contents: contents, requiresSharedHistory: true)]
        case .unreadable(let description): throw DocumentOpenError.readFailed(description: description)
        }
    }

    /// The next write replaces the kept copy.
    func discardConflictCopies(_ copies: [SpaceFileConflictCopy]) throws {
        lock.withLock { state.earlierCopy = .none }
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
        let settled = lock.withLock { state.mergedRevision == state.revision ? state.settledMetadata : nil }
        guard let settled else { return false }
        return settled.metadata == metadata && timing.now() < settled.expiry
    }

    /// Returns `metadata` as a proof for later checks, or `nil` when the document was modified too recently.
    func settled(_ metadata: DocumentMetadata) -> SettledMetadata? {
        let now = timing.now()
        guard let modificationDate = metadata.modificationDate,
              now.timeIntervalSince(modificationDate) > Constants.settledModificationAge else { return nil }
        return SettledMetadata(metadata: metadata, expiry: now.addingTimeInterval(Constants.settledMetadataLifetime))
    }

    func earlierCopy(besides remote: Data) -> EarlierCopy {
        do {
            guard let copy = try workingCopies.contents(for: url), copy != remote else { return .none }
            return .offered(copy)
        } catch {
            Logger.shared.error("[DocumentSpaceFile] can't read the kept copy: \(error)")
            return .unreadable(description: String(describing: error))
        }
    }

    /// Returns the bytes this device was writing when only `remote` got into the document, or `nil` when `remote`
    /// has another origin.
    func interruptedWrite(
        thatLeft remote: Data,
        keeping kept: Data
    ) -> Data? {
        guard !remote.isStart(of: kept) else { return kept }
        do {
            guard let interrupted = try workingCopies.interruptedWrite(for: url), remote.isStart(of: interrupted) else { return nil }
            return interrupted
        } catch {
            Logger.shared.error("[DocumentSpaceFile] can't read what an interrupted write was writing: \(error)")
            return nil
        }
    }

    func didOpen(
        _ remote: ReadDocument,
        leaving copy: EarlierCopy
    ) -> SpaceFileVersion {
        lock.withLock {
            state.setKnown(remote.contents, metadata: remote.settledMetadata)
            state.mergedRevision = state.revision
            state.earlierCopy = copy
            state.isOpen = true
            return state.version
        }
    }

    /// Returns the bytes to write, once this device has kept them.
    ///
    /// Loses nothing kept earlier: a copy the store couldn't merge is set aside first.
    func keepContentsToWrite() throws -> KeptContents {
        guard let delegate else { throw DocumentOpenError.readFailed(description: "No delegate") }
        keepLock.lock()
        defer { keepLock.unlock() }
        let contents = try delegate.spaceFileContentsForWrite()
        do {
            if hasUnmergedCopy {
                try workingCopies.setAside(for: url)
                lock.withLock { state.earlierCopy = .none }
                Logger.shared.warning("[DocumentSpaceFile] set the kept copy aside: it was never merged")
            }
            if let interrupted = lock.withLock({ state.interruptedWrite }), interrupted != contents, !interrupted.isStart(of: contents) {
                try workingCopies.saveInterruptedWrite(interrupted, for: url)
            }
            try workingCopies.save(contents, for: url)
        } catch {
            Logger.shared.error("[DocumentSpaceFile] can't keep a copy of the changes: \(error)")
            lock.withLock {
                state.needsWrite = true
                // A write that runs now doesn't have these changes.
                state.keptNumber += 1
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
            try startWrite(of: kept)
            try await access.write(kept.contents, to: url)
        }
        return finishWrite(of: kept)
    }

    /// Remembers what is written, also for the next launch: the write can end halfway.
    ///
    /// The kept copy usually tells. A newer one that replaced it may not begin with the bytes written now.
    func startWrite(of kept: KeptContents) throws {
        keepLock.lock()
        defer { keepLock.unlock() }
        let isReplaced = lock.withLock {
            state.interruptedWrite = kept.contents
            return state.keptNumber != kept.number
        }
        if isReplaced {
            try workingCopies.saveInterruptedWrite(kept.contents, for: url)
        }
    }

    func finishWrite(of kept: KeptContents) -> SpaceFileVersion {
        keepLock.lock()
        defer { keepLock.unlock() }
        workingCopies.removeInterruptedWrite(for: url)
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
