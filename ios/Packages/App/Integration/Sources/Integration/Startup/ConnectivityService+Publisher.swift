import Combine
import CoreUtilities

extension ConnectivityService {
    // TODO(KEEP-136): delete this bridge when SharedAccess reads the stream itself.
    /// The online state as a publisher, for the view models that still read Combine.
    ///
    /// It replays the latest value to each subscriber and starts as `true`, like the stream. The stream is read
    /// until the publisher and its subscriptions are gone.
    func onlinePublisher() -> AnyPublisher<Bool, Never> {
        let bridge = OnlineBridge(updates: onlineUpdates())
        return bridge.subject
            .removeDuplicates()
            // swiftlint:disable:next trailing_closure - the closure is receiveCancel, not the first parameter
            .handleEvents(receiveCancel: { _ = bridge })
            .eraseToAnyPublisher()
    }
}

// MARK: - Private Types

private final class OnlineBridge {
    // MARK: - Public Variables

    let subject: CurrentValueSubject<Bool, Never>

    // MARK: - Constructors

    init(updates: AsyncStream<Bool>) {
        let subject = CurrentValueSubject<Bool, Never>(true)
        self.subject = subject
        task = Task {
            for await isOnline in updates {
                subject.send(isOnline)
            }
        }
    }

    deinit {
        task.cancel()
    }

    // MARK: - Private Variables

    private let task: Task<Void, Never>
}
