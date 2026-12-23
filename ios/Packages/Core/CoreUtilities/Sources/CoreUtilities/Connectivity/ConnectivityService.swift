/// The platform's report of whether a network path is usable.
///
/// A usable path does not prove that the internet is reachable.
public protocol ConnectivityService: Sendable {
    /// The connection state: the current value first, then every change.
    ///
    /// It starts as `true` while the platform has not reported yet, so a slow start never shows a false
    /// offline state. Cancelling the stream stops its updates; the platform's monitor may keep running.
    func onlineUpdates() -> AsyncStream<Bool>
}
