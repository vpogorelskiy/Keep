import Foundation

/// The writes of one open file that nobody waits for. They run one after another.
///
/// Requests made while a write runs lead to one more write, which has all their changes.
final class BackgroundWrites: @unchecked Sendable {
    // MARK: - Public Methods

    /// Runs `write` soon, unless one that hasn't started yet already covers the request.
    func request(_ write: @escaping () async -> Void) {
        lock.withLock {
            guard !isCancelled else { return }
            isRequested = true
            guard task == nil else { return }
            task = Task {
                while self.takeRequest() {
                    await write()
                }
            }
        }
    }

    /// Drops the writes that haven't started, and every later request.
    func cancel() {
        lock.withLock {
            isCancelled = true
            isRequested = false
        }
    }

    /// Waits until every requested write has run.
    func finish() async {
        while let task = lock.withLock({ task }) {
            await task.value
        }
    }

    // MARK: - Private Variables

    private let lock = NSLock()
    private var isRequested = false
    private var isCancelled = false
    private var task: Task<Void, Never>?
}

// MARK: - Private Methods

private extension BackgroundWrites {
    func takeRequest() -> Bool {
        lock.withLock {
            guard isRequested else {
                task = nil
                return false
            }
            isRequested = false
            return true
        }
    }
}
