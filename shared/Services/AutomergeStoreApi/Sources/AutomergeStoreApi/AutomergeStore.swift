import Foundation

/// The Automerge document the app works on, opened from its local file or a shared file.
public protocol AutomergeStore {
    /// Opens the document the app is linked to.
    ///
    /// Opens the shared file when there is a link, otherwise the local file. Call it at app launch and
    /// to retry a failed open. It does nothing once the document is open. Cancelling the calling task
    /// cancels a wait for iCloud.
    ///
    /// - Throws: `DocumentOpenError` when the document can't be opened. The file is left untouched.
    func configure() async throws
}
