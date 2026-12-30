import Automerge
@testable import AutomergeStore
import Foundation

/// The previous entity reader, kept to prove the new reader returns the same entities
/// (`EntityReaderParityTests`) and to compare their cost (`DocumentCostBenchmarkTests`). Includes
/// its reading of conflicting `RecurringRule` root maps (`mergesConflictingMaps`).
///
/// Decodes entities from the Automerge document, undoing the storage layout applied by
/// `AutomergeDiffWriter` (see `DocumentSchema.CollectionLayout`) and skipping tombstoned ids
/// (see `Tombstones`).
struct LegacyAutomergeEntityReader {

    // MARK: - Public Methods

    /// Decodes the entities of `collection` with the given ids (all entities when `ids` is nil).
    /// Each result is either the decoded entity or the decoding error for that id.
    func read<T: Decodable>(
        _ type: T.Type,
        collection: String,
        ids: [String]? = nil,
        from document: Document
    ) throws -> [(id: String, result: Result<T, Error>)] {
        let maps = try DocumentSchema.collectionMaps(collection, in: document)
        guard !maps.isEmpty else { return [] }
        let deletedIds = try Tombstones.deletedIds(collection: collection, in: document)
        let entityIds = (ids ?? Self.allIds(in: maps, of: document)).filter { !deletedIds.contains($0) }
        let layout = DocumentSchema.layout(for: collection)

        guard !layout.matchesCodableLayout || maps.count > 1 else {
            let decoder = AutomergeDecoder(doc: document)
            return entityIds.map { id in
                (id, Result { try decoder.decode(T.self, from: [AnyCodingKey(collection), AnyCodingKey(id)]) })
            }
        }

        // Otherwise copy each entity into a scratch document in its Codable layout, then decode.
        let scratch = Document()
        var presentIds: [String] = []
        for id in entityIds {
            guard let entityId = try Self.entityMap(id, in: maps, of: document) else { continue }
            let target = try scratch.putObject(obj: .ROOT, key: id, ty: .Map)
            try restoreCodableLayout(entityId, of: document, layout: layout, into: scratch, target: target)
            presentIds.append(id)
        }
        let decoder = AutomergeDecoder(doc: scratch)
        return presentIds.map { id in
            (id, Result { try decoder.decode(T.self, from: [AnyCodingKey(id)]) })
        }
    }
}

// MARK: - Private Methods

private extension LegacyAutomergeEntityReader {
    /// The ids of every map, those of the visible (first) map first.
    static func allIds(in maps: [ObjId], of document: Document) -> [String] {
        guard maps.count > 1 else { return maps.first.map { document.keys(obj: $0) } ?? [] }
        var seen = Set<String>()
        return maps.flatMap { document.keys(obj: $0) }.filter { seen.insert($0).inserted }
    }

    /// The entity's map in the first of `maps` that has it, so the visible map wins.
    static func entityMap(_ id: String, in maps: [ObjId], of document: Document) throws -> ObjId? {
        for map in maps {
            if case .Object(let entityId, .Map) = try document.get(obj: map, key: id) {
                return entityId
            }
        }
        return nil
    }

    func restoreCodableLayout(
        _ entityId: ObjId,
        of document: Document,
        layout: DocumentSchema.CollectionLayout,
        into scratch: Document,
        target: ObjId
    ) throws {
        let groupNames = Set(layout.groups.map(\.name))
        for key in document.keys(obj: entityId) {
            guard let value = try document.get(obj: entityId, key: key) else { continue }
            if groupNames.contains(key), case .Object(let groupId, .Map) = value {
                for field in document.keys(obj: groupId) {
                    guard let fieldValue = try document.get(obj: groupId, key: field) else { continue }
                    try AutomergeTree.put(fieldValue, from: document, into: scratch, obj: target, key: field)
                }
            } else if layout.setFields.contains(key), case .Object(let setId, .Map) = value {
                let listId = try scratch.putObject(obj: target, key: key, ty: .List)
                for (index, element) in document.keys(obj: setId).sorted().enumerated() {
                    try scratch.insert(obj: listId, index: UInt64(index), value: .String(element))
                }
            } else {
                try AutomergeTree.put(value, from: document, into: scratch, obj: target, key: key)
            }
        }
        for (field, placeholder) in layout.derivedFields where try scratch.get(obj: target, key: field) == nil {
            switch placeholder {
            case .scalar(let value):
                try scratch.put(obj: target, key: field, value: value)
            }
        }
    }
}
