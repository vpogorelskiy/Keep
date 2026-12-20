import Automerge
import CoreUtilities
import Foundation
import StorageApi

/// Turns the patches of a merge into the entities it touched.
///
/// Observers update only those entities instead of rebuilding from the whole document.
///
/// A patch's path runs from the root down to the object it changed:
/// - `[collection, id, ...]`: a field, group or set of an existing entity changed.
/// - `[collection]` with key `id`: the entity map was created, replaced or deleted.
/// - `[Tombstones]` with key `"<collection>/<id>"`: the entity was deleted.
/// - `[]` with key `formatVersion`: ignored (see ``DocumentSchema/formatVersionKey``).
/// - Anything in a retired collection (``DocumentSchema/retiredCollectionKeys``): its root map, its
///   entities or its tombstones. Ignored.
/// - `[]` with the key of a collection that merges conflicting maps: see ``changes(from:in:)``.
///
/// Anything else, such as another root-level change, is reported as `.all`.
enum DocumentChangeExtractor {

    private enum Constants {
        /// Path length of a patch to a root map itself (a collection or the tombstones).
        static let rootMapPathLength = 1
        /// Position of the entity id in the path of a patch inside an entity.
        static let entityIdPathIndex = 1
    }

    /// Returns the changes of a merge into `document`.
    ///
    /// A collection whose root map can exist more than once
    /// (``DocumentSchema/CollectionLayout/mergesConflictingMaps``) gets special care, since it is small
    /// and re-reading it is cheap:
    /// - a merge that created or replaced its root map (two devices created it offline) reports every
    ///   id of every map instead of `.all`, which would rebuild the whole store;
    /// - ids held only by a losing map are always added: Automerge reports no patches for changes
    ///   inside such a map, so `patches` may be empty for a merge that did bring such a change.
    static func changes(from patches: [Patch], in document: Document) -> DocumentChanges {
        let merging = DocumentCollection.allCases.filter { DocumentSchema.layout(for: $0).mergesConflictingMaps }
        let replacedRoots = Set(patches.compactMap { replacedRoot(by: $0, among: merging) })
        let otherPatches = patches.filter { replacedRoot(by: $0, among: merging) == nil }
        guard case .entities(var entities) = changes(from: otherPatches) else { return .all }
        do {
            for collection in merging {
                let ids = replacedRoots.contains(collection)
                    ? try DocumentSchema.collectionMaps(collection.rawValue, in: document).reduce(into: Set<String>()) {
                        $0.formUnion(document.keys(obj: $1))
                    }
                    : try DocumentSchema.idsOutsideVisibleMap(collection.rawValue, in: document)
                if !ids.isEmpty {
                    entities[collection, default: []].formUnion(ids)
                }
            }
        } catch {
            Logger.shared.error("[DocumentChangeExtractor] could not list conflicting collection maps, reporting all: \(error)")
            return .all
        }
        return .entities(entities)
    }

    /// Merges `incoming` into `document` and reports what it changed, or `nil` when it brought nothing new.
    ///
    /// A merge whose changes all landed in a conflicting root map that lost produces no patches, so
    /// "new" is decided by the heads, not by the patches.
    static func merge(
        _ incoming: Document,
        into document: Document
    ) throws -> DocumentChanges? {
        let headsBefore = document.heads()
        let patches = try document.mergeWithPatches(other: incoming)
        guard !patches.isEmpty || document.heads() != headsBefore else { return nil }
        return changes(from: patches, in: document)
    }

    static func changes(from patches: [Patch]) -> DocumentChanges {
        var entities: [DocumentCollection: Set<String>] = [:]
        for patch in patches {
            // The format version isn't an entity, and no device reads it after opening.
            if patch.path.isEmpty, changedKey(of: patch.action) == DocumentSchema.formatVersionKey { continue }
            // A retired collection (ADR 0047) isn't in the local store, so its changes change nothing there.
            if touchesRetiredCollection(patch) { continue }
            guard let (collection, id) = entity(touchedBy: patch) else { return .all }
            entities[collection, default: []].insert(id)
        }
        return .entities(entities)
    }
}

// MARK: - Private Methods

private extension DocumentChangeExtractor {
    /// Returns the collection among `merging` whose root map `patch` created or replaced, if any.
    static func replacedRoot(by patch: Patch, among merging: [DocumentCollection]) -> DocumentCollection? {
        guard patch.path.isEmpty,
              let key = changedKey(of: patch.action),
              let collection = DocumentCollection(rawValue: key),
              merging.contains(collection) else { return nil }
        return collection
    }

    static func entity(touchedBy patch: Patch) -> (collection: DocumentCollection, id: String)? {
        guard case .Key(let rootKey)? = patch.path.first?.prop else { return nil }
        if rootKey == Tombstones.mapKey {
            guard patch.path.count == Constants.rootMapPathLength,
                  let key = changedKey(of: patch.action),
                  let entity = Tombstones.entity(forKey: key),
                  let collection = DocumentCollection(rawValue: entity.collection) else { return nil }
            return (collection, entity.id)
        }
        guard let collection = DocumentCollection(rawValue: rootKey) else { return nil }
        if patch.path.count > Constants.entityIdPathIndex {
            guard case .Key(let id) = patch.path[Constants.entityIdPathIndex].prop else { return nil }
            return (collection, id)
        }
        guard let id = changedKey(of: patch.action) else { return nil }
        return (collection, id)
    }

    /// Whether `patch` changes a retired root collection, its root key or one of its tombstones.
    static func touchesRetiredCollection(_ patch: Patch) -> Bool {
        guard case .Key(let rootKey)? = patch.path.first?.prop else {
            return changedKey(of: patch.action).map(DocumentSchema.retiredCollectionKeys.contains) ?? false
        }
        if rootKey == Tombstones.mapKey {
            guard patch.path.count == Constants.rootMapPathLength,
                  let key = changedKey(of: patch.action),
                  let entity = Tombstones.entity(forKey: key) else { return false }
            return DocumentSchema.retiredCollectionKeys.contains(entity.collection)
        }
        return DocumentSchema.retiredCollectionKeys.contains(rootKey)
    }

    static func changedKey(of action: PatchAction) -> String? {
        switch action {
        case .Put(_, .Key(let key), _), .DeleteMap(_, let key), .Conflict(_, .Key(let key)):
            return key
        default:
            return nil
        }
    }
}
