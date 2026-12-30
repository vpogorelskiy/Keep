import Foundation

/// A value that many readers follow as `AsyncStream`s: the current value first, then every change.
///
/// It replaces a `CurrentValueSubject` without Combine (ADR 0074). Each `updates()` call makes its own
/// stream, which ends when its reading task is cancelled. Registering a reader and handing it the current
/// value happen under one lock, so a value sent in between is never lost, and every reader gets the
/// values in the order they were sent.
///
/// The values are whole snapshots, so by default a reader that is busy keeps only the newest unread one.
/// Pass `.unbounded` when a reader must see every transition (a document's availability).
public final class ValueBroadcast<Value: Sendable>: @unchecked Sendable {
    // MARK: - Public Variables

    public var value: Value {
        lock.withLock { current }
    }

    /// The number of streams whose reader is still there.
    public var readerCount: Int {
        lock.withLock { readers.count }
    }

    // MARK: - Constructors

    public init(
        _ initial: Value,
        bufferingPolicy: AsyncStream<Value>.Continuation.BufferingPolicy = .bufferingNewest(1)
    ) {
        current = initial
        self.bufferingPolicy = bufferingPolicy
    }

    // MARK: - Public Methods

    /// Makes the value current and hands it to every reader before it returns.
    public func send(_ value: Value) {
        lock.withLock {
            current = value
            readers.yield(value)
        }
    }

    /// Streams the current value, then every later one, until the reading task is cancelled.
    public func updates() -> AsyncStream<Value> {
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self, bufferingPolicy: bufferingPolicy)
        let id = UUID()
        continuation.onTermination = { [weak self] _ in self?.removeReader(id) }
        lock.withLock {
            readers.add(continuation, id: id)
            continuation.yield(current)
        }
        return stream
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private let bufferingPolicy: AsyncStream<Value>.Continuation.BufferingPolicy
    private var current: Value
    private var readers = StreamReaders<Value>()
}

public extension ValueBroadcast where Value: Equatable {
    /// Sends `value` only when it differs from the current one, like Combine's `removeDuplicates()`.
    func sendIfChanged(_ value: Value) {
        lock.withLock {
            guard current != value else { return }
            current = value
            readers.yield(value)
        }
    }
}

// MARK: - Private Methods

private extension ValueBroadcast {
    func removeReader(_ id: UUID) {
        lock.withLock { readers.remove(id) }
    }
}
