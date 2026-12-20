#if canImport(Combine)
import Combine
#else
import OpenCombine
#endif
import Foundation

public extension Publisher {
    /// Async/await wrapper for publisher.
    func async() async throws -> Output where Failure == Error {
        try await withCheckedThrowingContinuation { continuation in
            var cancellable: AnyCancellable?

            cancellable = first()
                .sink { completion in
                    switch completion {
                    case .finished:
                        break
                    case .failure(let error):
                        continuation.resume(throwing: error)
                    }
                    cancellable?.cancel()
                } receiveValue: { value in
                    continuation.resume(returning: value)
                }
        }
    }

    /// Weak assign to avoid retain cycles.
    func weakAssign<Root: AnyObject>(
        to keyPath: ReferenceWritableKeyPath<Root, Output>,
        on object: Root
    ) -> AnyCancellable where Failure == Never {
        sink { [weak object] value in
            object?[keyPath: keyPath] = value
        }
    }
}

public extension Publisher where Failure == Never {
    /// Converts to async sequence.
    var values: AsyncPublisher<Self> {
        AsyncPublisher(self)
    }
}

/// Async sequence wrapper for Publisher.
public struct AsyncPublisher<P: Publisher>: AsyncSequence where P.Failure == Never {
    public typealias Element = P.Output

    private let publisher: P

    init(_ publisher: P) {
        self.publisher = publisher
    }

    /// Iterates the values a publisher sends.
    public struct Iterator: AsyncIteratorProtocol {
        fileprivate var subscription: AnyCancellable?
        fileprivate var continuation: AsyncStream<P.Output>.Continuation?
        fileprivate let stream: AsyncStream<P.Output>

        init(_ publisher: P) {
            var subscription: AnyCancellable?
            let stream = AsyncStream<P.Output> { continuation in
                subscription = publisher.sink { value in
                    continuation.yield(value)
                }
            }

            self.stream = stream
            self.subscription = subscription
        }

        public mutating func next() async -> P.Output? {
            await stream.first { _ in true }
        }
    }

    public func makeAsyncIterator() -> Iterator {
        Iterator(publisher)
    }
}
