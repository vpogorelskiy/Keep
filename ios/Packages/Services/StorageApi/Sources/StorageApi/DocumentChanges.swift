import Foundation

/// What an external change to the synced document touched.
public enum DocumentChanges: Equatable, Sendable {
    /// Anything may have changed: observers should rebuild from the whole document.
    case all
    /// Only these entities changed (created, edited or deleted), keyed by collection.
    case entities([DocumentCollection: Set<String>])

    // MARK: - Public Methods

    /// Whether the change may have touched an entity of one of `collections` (always for `.all`).
    public func touches(_ collections: Set<DocumentCollection>) -> Bool {
        switch self {
        case .all:
            return true
        case .entities(let entities):
            return entities.contains { collection, ids in collections.contains(collection) && !ids.isEmpty }
        }
    }
}
