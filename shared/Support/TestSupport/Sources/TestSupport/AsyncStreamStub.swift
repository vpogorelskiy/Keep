import Foundation

/// A source of `AsyncStream`s that a test feeds by hand.
///
/// Like a repository's stream, each one starts with the latest value, if there is one.
public final class AsyncStreamStub<Value: Sendable>: @unchecked Sendable {
    // MARK: - Public Variables

    /// The number of streams whose reader is still there.
    public var activeStreamCount: Int {
        lock.withLock { continuations.count }
    }

    // MARK: - Constructors

    public init(_ initial: Value? = nil) {
        latest = initial
    }

    // MARK: - Public Methods

    public func send(_ value: Value) {
        let readers = lock.withLock {
            latest = value
            return Array(continuations.values)
        }
        readers.forEach { $0.yield(value) }
    }

    public func makeStream() -> AsyncStream<Value> {
        let id = UUID()
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self)
        continuation.onTermination = { [weak self] _ in self?.remove(id) }
        let current = lock.withLock {
            continuations[id] = continuation
            return latest
        }
        if let current {
            continuation.yield(current)
        }
        return stream
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var latest: Value?
    private var continuations: [UUID: AsyncStream<Value>.Continuation] = [:]
}

// MARK: - Private Methods

private extension AsyncStreamStub {
    func remove(_ id: UUID) {
        lock.withLock { continuations[id] = nil }
    }
}
