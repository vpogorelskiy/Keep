import Combine
import StorageApi

/// Which recovery screen the app needs, if any.
public enum DocumentRecoverySituation: Equatable, Sendable {
    /// The shared file (or a local file that couldn't be repaired) can't be opened.
    case fileProblem
}

/// Opens the synced document and decides when the recovery screen is needed.
@MainActor
public protocol DocumentOpenCoordinating: AnyObject {
    var availabilityPublisher: AnyPublisher<DocumentAvailability, Never> { get }
    var recoverySituationPublisher: AnyPublisher<DocumentRecoverySituation?, Never> { get }

    func start()
    /// Tries the open again and returns whether the document is available afterwards.
    func retry() async -> Bool
    func cancelOpen()
    /// Stops foreground retries and re-checks while the recovery screen is running something.
    func setAutomaticChecksPaused(_ paused: Bool)
    func recheckOpenDocument() async
}
