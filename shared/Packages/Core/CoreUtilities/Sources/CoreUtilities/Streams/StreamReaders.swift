import Foundation

/// The open streams of a broadcast. Not thread-safe: its owner guards it with its own lock.
///
/// `yield` never calls an `onTermination` handler, so yielding under the owner's lock can't deadlock with
/// a reader that goes away at the same time; that reader waits for the lock and is then removed.
struct StreamReaders<Element: Sendable> {
    // MARK: - Public Variables

    var count: Int {
        continuations.count
    }

    // MARK: - Public Methods

    mutating func add(_ continuation: AsyncStream<Element>.Continuation, id: UUID) {
        continuations[id] = continuation
    }

    mutating func remove(_ id: UUID) {
        continuations[id] = nil
    }

    func yield(_ element: Element) {
        for continuation in continuations.values {
            continuation.yield(element)
        }
    }

    // MARK: - Private Variables

    private var continuations: [UUID: AsyncStream<Element>.Continuation] = [:]
}
