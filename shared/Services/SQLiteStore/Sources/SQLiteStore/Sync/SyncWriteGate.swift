import CoreUtilities
import Foundation
import StorageApi

/// Keeps the local store a faithful projection of the shared Automerge document, and keeps writes out of
/// both stores while there is no valid document.
///
/// Repositories write to the local store and then to the document. Three things could make them
/// disagree:
/// - A rehydration (clear the store, rebuild from the document) running between those two writes
///   would rebuild from a document that doesn't contain the write yet, dropping it from the store.
/// - A failed document write after a successful store write.
/// - A write made while no document can receive it.
///
/// Repository writes and rehydrations therefore run one at a time through this gate, any failed
/// write asks for a resync so the store is rebuilt from the document, and a write is held or refused
/// before it starts while the document isn't open (see `Access`).
public actor SyncWriteGate {
    // MARK: - Public Variables

    /// What happens to a repository write that arrives now. Rehydrations aren't affected.
    public enum Access: Equatable, Sendable {
        case open
        /// An open is in progress: the write waits for its result.
        case holding
        /// No valid document: the write fails with `DocumentUnavailableError` before touching anything.
        case refusing(DocumentAvailability)
    }

    public private(set) var access: Access

    // MARK: - Constructors

    public init(access: Access = .open) {
        self.access = access
    }

    // MARK: - Public Methods

    /// Called after a write fails. Set by the hydration service to schedule a rehydration; it must
    /// not run the rehydration synchronously, since the gate is still held.
    public func setResyncHandler(_ handler: @escaping () -> Void) {
        resyncHandler = handler
    }

    /// Runs a repository write (store + document) exclusively, once writes are allowed. Requests a
    /// resync when the write fails, unless it was cancelled or refused before it started.
    /// - Throws: `DocumentUnavailableError` when there is no valid document.
    public func write<T>(_ operation: () async throws -> T) async throws -> T {
        try await acquireForWrite()
        defer { release() }
        do {
            return try await operation()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            Logger.shared.error("[SyncWriteGate] write failed, requesting resync: \(error)")
            resyncHandler?()
            throw error
        }
    }

    /// Runs `operation` once no other write or rehydration is in progress, whatever the access.
    public func exclusively<T>(_ operation: () async throws -> T) async rethrows -> T {
        await acquire()
        defer { release() }
        return try await operation()
    }

    /// Lets writes through, including any being held.
    public func open() {
        setAccess(.open)
    }

    /// Makes new writes wait for the result of an open. Once writes are being refused they stay
    /// refused until the document opens, so a retry can't leave a write waiting.
    public func hold() async {
        if case .refusing = access { return }
        await acquire()
        defer { release() }
        setAccess(.holding)
    }

    /// Refuses writes, including any being held. Waits for a write already running to finish.
    public func refuse(because availability: DocumentAvailability) async {
        await acquire()
        defer { release() }
        setAccess(.refusing(availability))
    }

    /// Re-checks the open shared file while no write runs. When the file is lost, writes are refused
    /// before the next one can start, so none can reach the store once the document has closed.
    public func recheckOpenSharedFile(_ cloudSharing: CloudSharingConfigurable) async {
        await acquire()
        defer { release() }
        await cloudSharing.recheckOpenSharedFile()
        if case .unavailable = cloudSharing.documentAvailability {
            setAccess(.refusing(cloudSharing.documentAvailability))
        }
    }

    // MARK: - Private Variables

    private var isBusy = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var heldWriters: [CheckedContinuation<Void, Never>] = []
    private var resyncHandler: (() -> Void)?
}

// MARK: - Private Methods

private extension SyncWriteGate {
    func acquire() async {
        while isBusy {
            await withCheckedContinuation { waiters.append($0) }
        }
        isBusy = true
    }

    func release() {
        isBusy = false
        if !waiters.isEmpty {
            waiters.removeFirst().resume()
        }
    }

    /// Access is checked again after the lock is taken: it can change while a write queues.
    func acquireForWrite() async throws {
        while true {
            while access == .holding {
                await withCheckedContinuation { heldWriters.append($0) }
            }
            await acquire()
            switch access {
            case .open:
                return
            case .refusing(let availability):
                release()
                throw DocumentUnavailableError(availability: availability)
            case .holding:
                release()
            }
        }
    }

    func setAccess(_ newAccess: Access) {
        access = newAccess
        guard newAccess != .holding else { return }
        let writers = heldWriters
        heldWriters = []
        writers.forEach { $0.resume() }
    }
}
