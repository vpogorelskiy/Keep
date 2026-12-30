import Foundation

/// Whether the synced document can be read and written right now.
public enum DocumentAvailability: Equatable, Sendable {
    case closed
    /// The document is being opened. `isDownloading` is true while iCloud downloads the file.
    case opening(isDownloading: Bool, origin: DocumentOpenOrigin = .automatic)
    case available
    /// The last open failed or was cancelled. The file was left as it was.
    case unavailable(DocumentOpenError)
}

/// Who started an open, which decides how the app waits for it.
public enum DocumentOpenOrigin: Equatable, Sendable {
    /// The app did (launch, retry): the app stays usable and the open has a time limit.
    case automatic
    /// The user chose a file: the app shows progress with Cancel, and there is no time limit.
    case userChosen
}

/// Why the synced document couldn't be opened. None of these cases modify the file.
public enum DocumentOpenError: Error, Equatable, Sendable {
    /// The app has no permission to read the file (e.g. its security scope couldn't be started).
    case accessDenied
    /// iCloud reported an error while downloading the file.
    case downloadFailed(description: String)
    /// The file's bytes aren't a document this app version can read (corrupt or from a newer version).
    case unreadable(description: String)
    /// Reading the file failed for another reason (e.g. a file-coordination error). Often temporary.
    case readFailed(description: String)
    /// The file doesn't exist and has no iCloud placeholder.
    case missing
    /// Sharing is set up, but the saved bookmark no longer resolves to a file.
    case sharedFileUnreachable
    case cancelled
    /// An automatic open didn't finish within its time limit (e.g. iCloud is unreachable). Often temporary.
    case timedOut
}

/// Thrown by storage reads and repository writes while the document isn't available.
public struct DocumentUnavailableError: Error, Equatable, Sendable {
    public let availability: DocumentAvailability

    public init(availability: DocumentAvailability) {
        self.availability = availability
    }
}
