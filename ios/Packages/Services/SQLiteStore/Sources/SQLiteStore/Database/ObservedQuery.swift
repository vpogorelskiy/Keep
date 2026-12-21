#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import CoreUtilities
import Foundation
import GRDB

/// A repository's published value (accounts, categories, …), kept up to date with the store.
///
/// It's read again when a committed transaction changes one of `tables` (another repository's write,
/// a hydration), and when the repository calls `reload()` after its own write, so the publisher
/// already shows the write when the repository method returns, as it did with SwiftData.
/// Reads run one after another: a later read never publishes an older value than an earlier one.
final class ObservedQuery<Value: Sendable>: @unchecked Sendable {
    // MARK: - Public Variables

    var publisher: AnyPublisher<Value, Never> {
        subject.eraseToAnyPublisher()
    }

    var value: Value {
        subject.value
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
        subject = CurrentValueSubject(initial)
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
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self, bufferingPolicy: .bufferingNewest(1))
        let subscription = subject.sink { continuation.yield($0) }
        continuation.onTermination = { _ in subscription.cancel() }
        return stream
    }

    /// Reads the value again and publishes it; returns once it's published.
    func reload() async {
        await enqueueReload(coalescing: false).value
    }

    // MARK: - Private Variables

    private let store: LocalStore
    private let fetch: @Sendable (Database) throws -> Value
    private let subject: CurrentValueSubject<Value, Never>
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
            subject.send(value)
        } catch {
            Logger.shared.error("[ObservedQuery] read failed: \(error)")
        }
    }
}
