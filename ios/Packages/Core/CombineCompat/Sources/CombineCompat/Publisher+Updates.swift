public extension Publisher where Failure == Never, Output: Sendable {
    /// Returns the publisher's values as a stream that keeps the newest unread one.
    ///
    /// Subscribes at once. The subscription ends when the stream finishes or the reading task is cancelled, and the
    /// stream finishes when the publisher completes. A stand-in until the use cases return streams themselves
    /// (ADR 0074).
    func updates() -> AsyncStream<Output> {
        let (stream, continuation) = AsyncStream.makeStream(of: Output.self, bufferingPolicy: .bufferingNewest(1))
        let subscription = sink(
            receiveCompletion: { _ in continuation.finish() },
            receiveValue: { continuation.yield($0) }
        )
        continuation.onTermination = { _ in subscription.cancel() }
        return stream
    }
}
