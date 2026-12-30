import Foundation

/// The state of the blocking recovery screen, as the app's root needs it.
///
/// The root shows `SharedAccessViewsFactory.buildDocumentRecoveryScreen()` over everything while ``isShowing`` is
/// `true` (ADR 0033).
@MainActor
public protocol DocumentRecoveryHandling: AnyObject {
    /// Whether the space file can't be used, or the screen has something left to say about it.
    var isShowing: Bool { get }

    /// Tells the screen's state that the root took the screen away.
    func screenClosed()
    /// Takes a file opened from outside the app while the screen is up, and asks before replacing data with it.
    func confirmIncomingFile(_ url: URL)
}
