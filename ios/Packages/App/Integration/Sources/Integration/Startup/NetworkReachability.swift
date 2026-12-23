import Combine
import CoreUtilities
import Foundation
import Network

/// Whether the device is online. The app's one ``ConnectivityService``; it starts watching on first use.
final class NetworkReachability: ConnectivityService, @unchecked Sendable {
    // MARK: - Public Methods

    func onlineUpdates() -> AsyncStream<Bool> {
        startIfNeeded()
        return AsyncStream { continuation in
            let subscription = subject.removeDuplicates().sink { continuation.yield($0) }
            continuation.onTermination = { _ in subscription.cancel() }
        }
    }

    // MARK: - Private Variables

    private let monitor = NWPathMonitor()
    private let subject = CurrentValueSubject<Bool, Never>(true)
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
        monitor.pathUpdateHandler = { [subject] path in
            subject.send(path.status == .satisfied)
        }
        monitor.start(queue: DispatchQueue(label: Constants.queueLabel))
    }
}
