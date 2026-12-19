#if ALLOW_IAP_BYPASS
import Foundation

/// Developer tools only: makes the document fail on demand, so the recovery journey can be tried
/// without a real failure. Compiled out of Release builds.
public protocol DocumentFailureSimulating: AnyObject {
    /// Every open fails while this is on.
    var keepsFailingOpens: Bool { get set }
    /// The next automatic open of a shared file, also after a relaunch, waits for the time limit.
    var slowsNextOpen: Bool { get set }
    /// Closes the open document without saving and reports it as unavailable.
    func simulateFileProblemNow() async
}
#endif
