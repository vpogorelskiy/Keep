import StorageApi

/// Which recovery screen the app needs, if any.
public enum DocumentRecoverySituation: Equatable, Sendable {
    /// The shared file (or a local file that couldn't be repaired) can't be opened.
    case fileProblem
}

/// Opens the synced document and decides when the recovery screen is needed.
@MainActor
public protocol DocumentOpenCoordinating: AnyObject {
    /// Whether the synced document is open, opening, or unavailable (and why).
    var availability: DocumentAvailability { get }
    /// Which recovery screen the app needs, if any.
    var recoverySituation: DocumentRecoverySituation? { get }

    func start()
    /// Tries the open again and returns whether the document is available afterwards.
    func retry() async -> Bool
    func cancelOpen()
    /// Stops foreground retries and re-checks while the recovery screen is running something.
    func setAutomaticChecksPaused(_ paused: Bool)
    func recheckOpenDocument() async
}
