/// Whether the device has a network connection.
///
/// The platform decides what "online" means: a network path that can reach the internet.
public protocol ConnectivityService: Sendable {
    /// The connection state: the current value first, then every change.
    ///
    /// It starts as `true` while the platform has not reported yet, so a slow start never shows a false
    /// offline state. The monitor stops with the stream.
    func onlineUpdates() -> AsyncStream<Bool>
}
