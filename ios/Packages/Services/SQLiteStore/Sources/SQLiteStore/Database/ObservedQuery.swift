import CoreUtilities
import Foundation
import GRDB

/// A repository's observed value (accounts, categories, …), kept up to date with the store.
///
/// It's read again when a committed transaction changes one of `tables` (another repository's write,
/// a hydration), and when the repository calls `reload()` after its own write, so every reader already
/// has the write when the repository method returns (ADR 0074).
/// Reads run one after another: a later read never yields an older value than an earlier one.
final class ObservedQuery<Value: Sendable>: @unchecked Sendable {
    // MARK: - Public Variables

    var value: Value {
        broadcast.value
    }

    /// The number of streams whose reader is still there.
    var readerCount: Int {
        broadcast.readerCount
    }

    // MARK: - Constructors

    /// Starts observing right away and schedules the first read.
    init(
        store: LocalStore,
        initial: Value,
        tables: [String],
        fetch: @escaping @Sendable (Database) throws -> Value
    ) {
        self.store = store
        self.fetch = fetch
        broadcast = ValueBroadcast(initial)
        let observation = DatabaseRegionObservation(tracking: tables.map { Table($0) as any DatabaseRegionConvertible })
        cancellable = observation.start(
            in: store.writer,
            onError: { error in Logger.shared.error("[ObservedQuery] observation stopped: \(error)") },
            onChange: { [weak self] _ in self?.requestReload() }
        )
        requestReload()
    }

    // MARK: - Public Methods

    /// Streams the current value, then every later one, until the reading task is cancelled.
    ///
    /// Only the newest unread value is kept: each is a whole snapshot, so a slow reader can skip some.
    func updates() -> AsyncStream<Value> {
        broadcast.updates()
    }

    /// Reads the value again and hands it to every reader; returns once it's handed over.
    func reload() async {
        await enqueueReload(coalescing: false).value
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let fetch: @Sendable (Database) throws -> Value
    private let broadcast: ValueBroadcast<Value>
    private let lock = NSLock()
    private var cancellable: AnyDatabaseCancellable?
    private var lastReload: Task<Void, Never>?
    /// A read is queued but hasn't started: a change notification can rely on it.
    private var hasQueuedReload = false
}

// MARK: - Private Methods

private extension ObservedQuery {
    func requestReload() {
        _ = enqueueReload(coalescing: true)
    }

    func enqueueReload(coalescing: Bool) -> Task<Void, Never> {
        lock.withLock {
            if coalescing, hasQueuedReload, let lastReload {
                return lastReload
            }
            let previous = lastReload
            hasQueuedReload = true
            let task = Task { [weak self] in
                await previous?.value
                await self?.read()
            }
            lastReload = task
            return task
        }
    }

    func read() async {
        lock.withLock { hasQueuedReload = false }
        do {
            let value = try await store.writer.read(fetch)
            broadcast.send(value)
        } catch {
            Logger.shared.error("[ObservedQuery] read failed: \(error)")
        }
    }
}
