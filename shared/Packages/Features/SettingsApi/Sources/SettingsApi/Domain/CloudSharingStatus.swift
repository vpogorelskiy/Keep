import Foundation

/// Whether the app syncs to a shared file, and which one.
public enum CloudSharingStatus: Equatable {
    case disabled
    case enabled(folderURL: URL, fileName: String)
}

