import Foundation

public extension NotificationCenter {
    /// Streams a value each time a notification named `name` is posted, until the reading task is cancelled.
    ///
    /// The observer is registered before the method returns, so nothing posted after the call is missed, even
    /// when the reader starts later. Posts that arrive while the reader is busy count as one: use it for
    /// triggers, not to count notifications.
    func events(named name: Notification.Name) -> AsyncStream<Void> {
        values(named: [name]) { _ in () }
    }

    /// Streams what `value` reads from each notification named in `names`, until the reading task is cancelled.
    ///
    /// The observers are registered before the method returns, as in ``events(named:)``. A reader that is
    /// busy gets only the newest value.
    ///
    /// - Parameter value: Reads the value on the posting thread. A `nil` skips the notification.
    func values<Value: Sendable>(
        named names: [Notification.Name],
        _ value: @escaping @Sendable (Notification) -> Value?
    ) -> AsyncStream<Value> {
        let (stream, continuation) = AsyncStream.makeStream(of: Value.self, bufferingPolicy: .bufferingNewest(1))
        let observers = names.map { name in
            ObserverToken(
                center: self,
                token: addObserver(forName: name, object: nil, queue: nil) { notification in
                    guard let value = value(notification) else { return }
                    continuation.yield(value)
                }
            )
        }
        continuation.onTermination = { _ in observers.forEach { $0.remove() } }
        return stream
    }
}

/// A registered observer, handed to the stream's termination handler, which may run on any thread.
///
/// Unchecked: `NotificationCenter` may be called from any thread, and the token is only passed back to it.
private struct ObserverToken: @unchecked Sendable {
    let center: NotificationCenter
    let token: any NSObjectProtocol

    func remove() {
        center.removeObserver(token)
    }
}
