import Foundation

public extension NotificationCenter {
    /// Streams a value each time a notification named `name` is posted, until the reading task is cancelled.
    ///
    /// The observer is registered before the method returns, so nothing posted after the call is missed, even
    /// when the reader starts later. Posts that arrive while the reader is busy count as one: use it for
    /// triggers, not to count notifications.
    func events(named name: Notification.Name) -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self, bufferingPolicy: .bufferingNewest(1))
        let observer = ObserverToken(
            center: self,
            token: addObserver(forName: name, object: nil, queue: nil) { _ in continuation.yield() }
        )
        continuation.onTermination = { _ in observer.remove() }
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
