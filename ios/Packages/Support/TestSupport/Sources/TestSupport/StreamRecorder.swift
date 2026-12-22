import Foundation

/// Reads a stream in a task and records what arrives, so a test can wait on it with `waitUntil`.
@MainActor
public final class StreamRecorder<Value: Sendable> {
    // MARK: - Public Variables

    public private(set) var values: [Value] = []
    /// Whether the reading loop has ended: the stream finished or the reader was stopped.
    public private(set) var hasFinished = false

    // MARK: - Constructors

    public init(_ stream: AsyncStream<Value>) {
        task = Task { [weak self] in
            for await value in stream {
                self?.values.append(value)
            }
            self?.hasFinished = true
        }
    }

    // MARK: - Public Methods

    /// Cancels the reading task, as a view going away does.
    public func stop() {
        task?.cancel()
    }

    // MARK: - Private Variables

    private var task: Task<Void, Never>?
}
