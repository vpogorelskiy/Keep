import Combine

public extension AnyPublisher where Output: Sendable, Failure == Never {
    /// Republishes a stream for a consumer that still takes a publisher.
    ///
    /// A temporary bridge while view models move off Combine (ADR 0074). Every subscription reads its
    /// own stream, and cancelling the subscription ends it. Values arrive off the main thread.
    static func following(_ makeStream: @escaping () -> AsyncStream<Output>) -> AnyPublisher {
        Deferred {
            // Keeps the latest value: the stream's first one can arrive before the subscriber is attached.
            let latest = CurrentValueSubject<Output?, Never>(nil)
            let stream = makeStream()
            let reading = Task {
                for await value in stream {
                    latest.send(value)
                }
                latest.send(completion: .finished)
            }
            return latest
                .compactMap { $0 }
                // A trailing closure could be taken for another of the optional handlers.
                // swiftlint:disable:next trailing_closure
                .handleEvents(receiveCancel: { reading.cancel() })
        }
        .eraseToAnyPublisher()
    }
}
