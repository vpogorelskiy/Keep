import Foundation
import StorageApi

/// Takes `.keep` files opened from outside the app (iCloud link, Files, AirDrop, Mail) and decides what
/// to show for them before anything is replaced.
///
/// The pending values are state, not events: a value that arrives while its reader is gone waits
/// until it is shown (ADR 0074).
@MainActor
public protocol IncomingFileHandling: AnyObject {
    /// Whether the incoming-file sheet has something to show.
    var isActive: Bool { get }
    /// The name of a space that arrived again while already in use, for an "up to date" toast; held
    /// until it is shown.
    var pendingUpToDateSpaceName: String? { get }
    /// Why opening the chosen file failed; held until the alert is dismissed.
    var openError: DocumentOpenError? { get }

    /// Starts working out what the file is. A file arriving while another is handled replaces it.
    func handle(url: URL)
    /// Closes the sheet without changing anything.
    func dismiss()
    /// Marks the "up to date" toast as shown.
    func clearPendingUpToDateSpaceName()
    func clearOpenError()
}
