import CoreUtilities
import Foundation

/// Whether the device is online. The app's one `ConnectivityService`; it starts watching on first use.
final class AndroidConnectivityService: ConnectivityService, @unchecked Sendable {
    // MARK: - Public Methods

    func onlineUpdates() -> AsyncStream<Bool> {
        startIfNeeded()
        return online.updates()
    }

    // MARK: - Private Variables

    private let monitor = NetworkMonitor()
    private let online = ValueBroadcast<Bool>(true)
    private let lock = NSLock()
    private var isStarted = false
}

// MARK: - Private Methods

private extension AndroidConnectivityService {
    func startIfNeeded() {
        lock.lock()
        defer { lock.unlock() }
        guard !isStarted else { return }
        isStarted = true
        if let failure = monitor.start(onChange: { [online] in online.sendIfChanged($0) }) {
            Logger.shared.warning("[AndroidConnectivityService] can't watch the network, assuming online: \(failure)")
        }
    }
}
