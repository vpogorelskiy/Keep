import Combine
import CoreUtilities

extension ConnectivityService {
    // TODO(KEEP-136): delete this bridge when SharedAccess reads the stream itself.
    /// The online state as a publisher, for the view models that still read Combine.
    ///
    /// It emits nothing until the stream reports its first value, so a screen opened while offline never sees a
    /// made-up `true`, and replays the latest value to each subscriber. The stream is read until the publisher and
    /// its subscriptions are gone.
    func onlinePublisher() -> AnyPublisher<Bool, Never> {
        let bridge = OnlineBridge(updates: onlineUpdates())
        return bridge.subject
            .compactMap { $0 }
            .removeDuplicates()
            // swiftlint:disable:next trailing_closure - the closure is receiveCancel, not the first parameter
            .handleEvents(receiveCancel: { _ = bridge })
            .eraseToAnyPublisher()
    }
}

// MARK: - Private Types

private final class OnlineBridge {
    // MARK: - Public Variables

    let subject: CurrentValueSubject<Bool?, Never>

    // MARK: - Constructors

    init(updates: AsyncStream<Bool>) {
        let subject = CurrentValueSubject<Bool?, Never>(nil)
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
