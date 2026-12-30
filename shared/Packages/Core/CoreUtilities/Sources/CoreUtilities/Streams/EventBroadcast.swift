import Foundation

/// Events that many readers follow as `AsyncStream`s, from the moment each starts reading.
///
/// It replaces a `PassthroughSubject` without Combine (ADR 0074). Each `events()` call makes its own
/// stream, which ends when its reading task is cancelled. Nothing is dropped: a busy reader gets every
/// event later, in the order they were sent.
public final class EventBroadcast<Event: Sendable>: @unchecked Sendable {
    // MARK: - Public Variables

    /// The number of streams whose reader is still there.
    public var readerCount: Int {
        lock.withLock { readers.count }
    }

    // MARK: - Constructors

    public init() {}

    // MARK: - Public Methods

    /// Hands `event` to every current reader before it returns.
    public func send(_ event: Event) {
        lock.withLock { readers.yield(event) }
    }

    /// Streams the events sent from now on, until the reading task is cancelled.
    public func events() -> AsyncStream<Event> {
        let (stream, continuation) = AsyncStream.makeStream(of: Event.self, bufferingPolicy: .unbounded)
        let id = UUID()
        continuation.onTermination = { [weak self] _ in self?.removeReader(id) }
        lock.withLock { readers.add(continuation, id: id) }
        return stream
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var readers = StreamReaders<Event>()
}

// MARK: - Private Methods

private extension EventBroadcast {
    func removeReader(_ id: UUID) {
        lock.withLock { readers.remove(id) }
    }
}
