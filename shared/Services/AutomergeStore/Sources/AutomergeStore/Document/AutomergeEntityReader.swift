import Automerge
import Foundation

/// Decodes entities from the Automerge document.
///
/// Undoes the storage layout that ``AutomergeDiffWriter`` applied (see ``DocumentSchema/CollectionLayout``)
/// and skips tombstoned ids (see ``Tombstones``).
///
/// Each entity is copied into a ``DocumentValue`` snapshot with one Automerge call per object: the
/// entity map and each field group, tag set or nested value. The layout is undone on the snapshot, and
/// ``DocumentValueDecoder`` decodes it with the entity's own `Decodable` conformance. Reading through
/// `AutomergeDecoder` instead costs a path lookup and a locked Automerge call per value, plus a scratch
/// document to undo the layout in.
struct AutomergeEntityReader {
    // MARK: - Public Methods

    /// Decodes the entities of `collection` with the given ids, or all of them when `ids` is `nil`.
    ///
    /// Each result is either the decoded entity or the error for that id, so one broken entity doesn't
    /// stop the others from loading. An id that isn't in the collection, or is tombstoned, has no result.
    func read<T: Decodable>(
        _ type: T.Type,
        collection: String,
        ids: [String]? = nil,
        from document: Document
    ) throws -> [(id: String, result: Result<T, Error>)] {
        let maps = try DocumentSchema.collectionMaps(collection, in: document)
        guard !maps.isEmpty else { return [] }
        let deletedIds = try Tombstones.deletedIds(collection: collection, in: document)
        let shape = EntityShape(collection: collection, layout: DocumentSchema.layout(for: collection))

        guard let ids else {
            return try Self.allEntries(in: maps, of: document)
                .filter { !deletedIds.contains($0.id) }
                .map { id, value -> (id: String, result: Result<T, Error>) in
                    (id, Result { try decode(type, id: id, value: value, shape: shape, from: document) })
                }
        }
        return ids.filter { !deletedIds.contains($0) }.compactMap { id -> (id: String, result: Result<T, Error>)? in
            do {
                guard let value = try Self.entityValue(id, in: maps, of: document) else { return nil }
                return (id, Result { try decode(type, id: id, value: value, shape: shape, from: document) })
            } catch {
                return (id, .failure(error))
            }
        }
    }
}

// MARK: - Private Methods

private extension AutomergeEntityReader {
    /// Returns every entity of the collection with its stored value.
    ///
    /// With conflicting root maps (``DocumentSchema/CollectionLayout/mergesConflictingMaps``), an id in
    /// several maps takes its value from the visible (first) map, unless only a losing map stores it as
    /// a map (see ``entityValue(_:in:of:)``). The visible map's ids come first.
    static func allEntries(in maps: [ObjId], of document: Document) throws -> [(id: String, value: Value)] {
        if maps.count == 1, let map = maps.first {
            return try document.mapEntries(obj: map).map { (id: $0.0, value: $0.1) }
        }
        var order: [String] = []
        var values: [String: Value] = [:]
        for map in maps {
            for (id, value) in try document.mapEntries(obj: map) {
                if let existing = values[id] {
                    if !isMap(existing), isMap(value) { values[id] = value }
                } else {
                    order.append(id)
                    values[id] = value
                }
            }
        }
        return order.compactMap { id in values[id].map { (id: id, value: $0) } }
    }

    /// Returns the stored value of `id`.
    ///
    /// The value comes from the first of `maps` that has it as a map, so the visible map wins. When none
    /// has it as a map, it is the first value found, which then fails to decode for that id alone.
    static func entityValue(_ id: String, in maps: [ObjId], of document: Document) throws -> Value? {
        var firstValue: Value?
        for map in maps {
            guard let value = try document.get(obj: map, key: id) else { continue }
            if isMap(value) { return value }
            firstValue = firstValue ?? value
        }
        return firstValue
    }

    static func isMap(_ value: Value) -> Bool {
        if case .Object(_, .Map) = value { return true }
        return false
    }

    /// What `read` needs to know about a collection, computed once per read.
    struct EntityShape {
        // MARK: - Public Variables

        let collection: String
        let layout: DocumentSchema.CollectionLayout
        let groupNames: Set<String>

        // MARK: - Constructors

        init(
            collection: String,
            layout: DocumentSchema.CollectionLayout
        ) {
            self.collection = collection
            self.layout = layout
            groupNames = Set(layout.groups.map(\.name))
        }
    }

    func decode<T: Decodable>(
        _ type: T.Type,
        id: String,
        value: Value,
        shape: EntityShape,
        from document: Document
    ) throws -> T {
        let codingPath = [AnyCodingKey(shape.collection), AnyCodingKey(id)]
        guard case .Object(let entityId, .Map) = value else {
            throw DecodingError.typeMismatch(T.self, .init(
                codingPath: codingPath,
                debugDescription: "The stored entity is \(value), not a map."
            ))
        }
        let fields = try codableFields(of: entityId, shape: shape, in: document)
        return try DocumentValueDecoder.decode(type, from: .map(fields), codingPath: codingPath)
    }

    /// Returns the entity's fields in its `Codable` layout.
    ///
    /// Stored keys are applied in the document's key order and a later one replaces an earlier one. A
    /// field stored both in a group and at the top level, as in a document written before the group
    /// existed, therefore resolves as it always has.
    func codableFields(
        of entityId: ObjId,
        shape: EntityShape,
        in document: Document
    ) throws -> [String: DocumentValue] {
        var fields: [String: DocumentValue] = [:]
        for (key, value) in try document.mapEntries(obj: entityId) {
            if shape.groupNames.contains(key), case .Object(let groupId, .Map) = value {
                for (field, fieldValue) in try DocumentValue.orderedEntries(of: groupId, in: document) {
                    fields[field] = fieldValue
                }
            } else if shape.layout.setFields.contains(key), case .Object(let setId, .Map) = value {
                fields[key] = .list(document.keys(obj: setId).sorted().map { .scalar(.String($0)) })
            } else {
                fields[key] = try DocumentValue(value, in: document)
            }
        }
        for (field, placeholder) in shape.layout.derivedFields where fields[field] == nil {
            switch placeholder {
            case .scalar(let value):
                fields[field] = .scalar(value)
            }
        }
        return fields
    }
}
