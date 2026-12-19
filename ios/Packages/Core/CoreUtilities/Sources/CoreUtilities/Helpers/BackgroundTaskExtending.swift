import Foundation

/// Keeps the app running after an intent has answered (a Siri entry, an Apple Pay payment).
///
/// So its draft can still be saved and its notification posted.
@MainActor
public protocol BackgroundTaskExtending {
    /// Starts a background task; call the returned closure when the work is done (calling it again
    /// does nothing).
    func begin(name: String) -> () -> Void
}
