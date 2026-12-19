import Automerge
import Foundation

/// Records deleted entity ids so that deletes win durably.
///
/// Deleting the entity's map key is not enough. A device that has not yet seen the delete can create
/// a new map at the same id, for example by re-saving it from an open edit screen, and the merge
/// would bring the entity back. Tombstones live in the root map `Tombstones`, keyed by
/// `"<collection>/<id>"` with the deletion time. Writes to a tombstoned id are refused and reads
/// skip tombstoned ids.
///
/// Documents created before tombstones existed get the map when a device first opens them. Two
/// devices doing that offline each create their own map, and a merge keeps both as conflicting
/// values of the root key with only one visible through `get`. Reads therefore look at every
/// conflicting map, so a tombstone written to the losing one still counts.
enum Tombstones {
    static let mapKey = "Tombstones"

    private enum Constants {
        /// Separates the collection from the id in a tombstone key. Part of the file format.
        static let keySeparator: Character = "/"
    }

    static func isDeleted(collection: String, id: String, in document: Document) throws -> Bool {
        let key = key(collection: collection, id: id)
        return try mapIds(in: document).contains { try document.get(obj: $0, key: key) != nil }
    }

    static func markDeleted(collection: String, id: String, in document: Document, at date: Date = Date()) throws {
        let mapId: ObjId
        if let existing = try self.mapId(in: document) {
            mapId = existing
        } else {
            mapId = try document.putObject(obj: .ROOT, key: mapKey, ty: .Map)
        }
        try document.put(obj: mapId, key: key(collection: collection, id: id), value: .Timestamp(date))
    }

    /// Removes the tombstones of `ids` from every `Tombstones` map.
    ///
    /// - Returns: `true` when it removed any.
    @discardableResult
    static func unmarkDeleted(collection: String, ids: [String], in document: Document) throws -> Bool {
        var changed = false
        for mapId in try mapIds(in: document) {
            for id in ids {
                let key = key(collection: collection, id: id)
                guard try document.get(obj: mapId, key: key) != nil else { continue }
                try document.delete(obj: mapId, key: key)
                changed = true
            }
        }
        return changed
    }

    static func deletedIds(collection: String, in document: Document) throws -> Set<String> {
        let prefix = "\(collection)\(Constants.keySeparator)"
        return Set(try mapIds(in: document).flatMap { mapId in
            document.keys(obj: mapId).compactMap { key in
                key.hasPrefix(prefix) ? String(key.dropFirst(prefix.count)) : nil
            }
        })
    }

    /// Returns the collection and id a tombstone key refers to.
    static func entity(forKey key: String) -> (collection: String, id: String)? {
        guard let separator = key.firstIndex(of: Constants.keySeparator) else { return nil }
        return (String(key[..<separator]), String(key[key.index(after: separator)...]))
    }
}

// MARK: - Private Methods

private extension Tombstones {
    static func key(collection: String, id: String) -> String {
        "\(collection)\(Constants.keySeparator)\(id)"
    }

    /// Returns the map writes go to, which is the one `get` returns.
    static func mapId(in document: Document) throws -> ObjId? {
        guard case .Object(let id, .Map) = try document.get(obj: .ROOT, key: mapKey) else { return nil }
        return id
    }

    /// Returns every map stored under `mapKey`, including ones that lost a concurrent creation.
    static func mapIds(in document: Document) throws -> [ObjId] {
        try document.getAll(obj: .ROOT, key: mapKey).compactMap { value in
            guard case .Object(let id, .Map) = value else { return nil }
            return id
        }
    }
}
