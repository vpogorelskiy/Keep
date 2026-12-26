import CoreUtilities
import Foundation
import Network

/// Whether the device is online. The app's one ``ConnectivityService``; it starts watching on first use.
final class NetworkReachability: ConnectivityService, @unchecked Sendable {
    // MARK: - Public Methods

    /// Streams whether the device is online: the current value first, then it after every change.
    ///
    /// Each call makes its own stream, which ends when the reading task is cancelled.
    func onlineUpdates() -> AsyncStream<Bool> {
        startIfNeeded()
        return online.updates()
    }

    // MARK: - Private Variables

    private let monitor = NWPathMonitor()
    private let online = ValueBroadcast<Bool>(true)
    private let lock = NSLock()
    private var isStarted = false

    private enum Constants {
        static let queueLabel = "NetworkReachability"
    }
}

// MARK: - Private Methods

private extension NetworkReachability {
    func startIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !isStarted else { return }
        isStarted = true
        monitor.pathUpdateHandler = { [online] path in
            online.sendIfChanged(path.status == .satisfied)
        }
        monitor.start(queue: DispatchQueue(label: Constants.queueLabel))
    }
}
