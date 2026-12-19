import Foundation

/// Where the synced document's sync stands.
public enum SyncStatus: Equatable {
    case idle
    case syncing
    case synced
    case error(String)
}
