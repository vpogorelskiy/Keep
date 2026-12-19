import Combine
import Foundation
import Network

/// Whether the device is online, for the Shared access sync line. Starts watching on first use.
final class NetworkReachability {
    // MARK: - Public Variables

    /// Emits the current value on subscription and every change after it.
    var isOnlinePublisher: AnyPublisher<Bool, Never> {
        startIfNeeded()
        return subject.removeDuplicates().eraseToAnyPublisher()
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
