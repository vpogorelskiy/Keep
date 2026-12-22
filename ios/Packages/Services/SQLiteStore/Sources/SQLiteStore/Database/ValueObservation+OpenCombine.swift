#if !canImport(Combine)
import CombineCompat
import GRDB

extension ValueObservation {
    /// GRDB's Combine publisher, which it builds only where Apple's Combine exists.
    ///
    /// The observation starts on subscription and stops when the subscription is cancelled.
    func publisher<Scheduler: ValueObservationScheduler>(
        in writer: any DatabaseWriter,
        scheduling scheduler: Scheduler
    ) -> AnyPublisher<Reducer.Value, Error> where Reducer: ValueReducer, Reducer.Value: Sendable {
        Deferred {
            // nil until the first fetched value.
            let values = CurrentValueSubject<Reducer.Value?, Error>(nil)
            let observation = self.start(
                in: writer,
                scheduling: scheduler,
                onError: { values.send(completion: .failure($0)) },
                onChange: { values.send($0) }
            )
            return values
                .compactMap { $0 }
                .handleEvents(receiveCancel: observation.cancel)
        }
        .eraseToAnyPublisher()
    }
}
#endif
