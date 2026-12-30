import Assets
import StorageApi

public extension DocumentOpenError {
    /// The alert message telling the user why the synced file couldn't be opened.
    var alertMessage: String {
        switch self {
        case .accessDenied:
            Strings.Common.documentAccessDenied
        case .downloadFailed:
            Strings.Common.documentDownloadFailed
        case .unreadable:
            Strings.Common.documentUnreadable
        case .readFailed, .cancelled, .timedOut:
            Strings.Common.documentReadFailed
        case .missing, .sharedFileUnreachable:
            Strings.Common.documentMissing
        }
    }
}
