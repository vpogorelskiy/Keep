import Automerge
import Foundation

/// Writes entities into the Automerge document touching only the values that changed.
///
/// `AutomergeEncoder` re-puts every field on each save. Each put is a new Automerge operation, so two
/// devices editing different fields of the same entity both rewrote all fields, and the merge kept one
/// device's whole version. Writing only the differences lets Automerge merge concurrent edits field
/// by field.
///
/// The entity is first encoded into a scratch document with `AutomergeEncoder`, so its values have the
/// representation `AutomergeDecoder` expects. ``DocumentValueDecoder`` follows the same rules when
/// reading. The scratch entity is then converted to the collection's storage layout (see
/// ``DocumentSchema/CollectionLayout``) and diffed against the live tree. ``AutomergeEntityReader``
/// converts the layout back when reading.
struct AutomergeDiffWriter {

    // MARK: - Public Methods

    /// Writes `entity` to `document[collection][id]`, creating the collection and entity maps when missing.
    ///
    /// - Returns: `true` when the document changed.
    @discardableResult
    func write<T: Encodable>(_ entity: T, collection: String, id: String, into document: Document) throws -> Bool {
        let scratch = Document()
        try AutomergeEncoder(doc: scratch).encode(entity)
        let layout = DocumentSchema.layout(for: collection)
        for field in layout.derivedFields.keys where try scratch.get(obj: .ROOT, key: field) != nil {
            try scratch.delete(obj: .ROOT, key: field)
        }
        try storeSetFields(layout.setFields, in: scratch)
        try nest(layout.groups, in: scratch)
        let atomicKeys = Set(layout.groups.map(\.name))

        let collectionId = try mapObject(in: document, parent: .ROOT, key: collection)
        if case .Object(let entityId, .Map) = try document.get(obj: collectionId, key: id) {
            return try syncMap(from: scratch, source: .ROOT, to: document, target: entityId, atomicKeys: atomicKeys)
        }
        let entityId = try document.putObject(obj: collectionId, key: id, ty: .Map)
        try syncMap(from: scratch, source: .ROOT, to: document, target: entityId, atomicKeys: atomicKeys)
        return true
    }
}

// MARK: - Private Methods

private extension AutomergeDiffWriter {
    func mapObject(in document: Document, parent: ObjId, key: String) throws -> ObjId {
        if case .Object(let id, .Map) = try document.get(obj: parent, key: key) {
            return id
        }
        return try document.putObject(obj: parent, key: key, ty: .Map)
    }

    /// Replaces each string list in the scratch entity map with a map `{element: true}`.
    func storeSetFields(_ fields: Set<String>, in scratch: Document) throws {
        for field in fields {
            guard case .Object(let listId, .List) = try scratch.get(obj: .ROOT, key: field) else { continue }
            let elements = try (0..<scratch.length(obj: listId)).compactMap { index -> String? in
                guard case .Scalar(.String(let element)) = try scratch.get(obj: listId, index: index) else { return nil }
                return element
            }
            let setId = try scratch.putObject(obj: .ROOT, key: field, ty: .Map)
            for element in elements {
                try scratch.put(obj: setId, key: element, value: .Boolean(true))
            }
        }
    }

    /// Moves each group's fields from the scratch entity map into a nested map under the group name.
    func nest(_ groups: [DocumentSchema.FieldGroup], in scratch: Document) throws {
        for group in groups {
            let groupId = try scratch.putObject(obj: .ROOT, key: group.name, ty: .Map)
            for field in group.fields {
                guard let value = try scratch.get(obj: .ROOT, key: field) else { continue }
                try AutomergeTree.put(value, from: scratch, into: scratch, obj: groupId, key: field)
                try scratch.delete(obj: .ROOT, key: field)
            }
        }
    }

    /// Applies the differences between two maps.
    ///
    /// Objects under `atomicKeys` are never merged into. When they differ they are replaced by a new
    /// object, so they win or lose as a whole.
    @discardableResult
    func syncMap(
        from source: Document,
        source sourceObj: ObjId,
        to target: Document,
        target targetObj: ObjId,
        atomicKeys: Set<String> = []
    ) throws -> Bool {
        var changed = false
        let sourceKeys = source.keys(obj: sourceObj)
        for key in sourceKeys {
            guard let sourceValue = try source.get(obj: sourceObj, key: key) else { continue }
            let targetValue = try target.get(obj: targetObj, key: key)
            switch sourceValue {
            case .Scalar(let scalar):
                if targetValue != .Scalar(scalar) {
                    try target.put(obj: targetObj, key: key, value: scalar)
                    changed = true
                }
            case .Object(let sourceChild, let type) where atomicKeys.contains(key):
                if case .Object(let targetChild, type) = targetValue,
                   try AutomergeTree.isEqual(type, source, sourceChild, target, targetChild) {
                    continue
                }
                try AutomergeTree.put(sourceValue, from: source, into: target, obj: targetObj, key: key)
                changed = true
            case .Object(let sourceChild, let type):
                if case .Object(let targetChild, type) = targetValue {
                    changed = try syncObject(type, from: source, source: sourceChild, to: target, target: targetChild) || changed
                } else {
                    let targetChild = try target.putObject(obj: targetObj, key: key, ty: type)
                    try syncObject(type, from: source, source: sourceChild, to: target, target: targetChild)
                    changed = true
                }
            }
        }
        for key in Set(target.keys(obj: targetObj)).subtracting(sourceKeys) {
            try target.delete(obj: targetObj, key: key)
            changed = true
        }
        return changed
    }

    @discardableResult
    func syncList(from source: Document, source sourceObj: ObjId, to target: Document, target targetObj: ObjId) throws -> Bool {
        var changed = false
        let sourceLength = source.length(obj: sourceObj)
        for index in 0..<sourceLength {
            guard let sourceValue = try source.get(obj: sourceObj, index: index) else { continue }
            let exists = index < target.length(obj: targetObj)
            let targetValue = exists ? try target.get(obj: targetObj, index: index) : nil
            switch sourceValue {
            case .Scalar(let scalar):
                if !exists {
                    try target.insert(obj: targetObj, index: index, value: scalar)
                    changed = true
                } else if targetValue != .Scalar(scalar) {
                    try target.put(obj: targetObj, index: index, value: scalar)
                    changed = true
                }
            case .Object(let sourceChild, let type):
                if case .Object(let targetChild, type) = targetValue {
                    changed = try syncObject(type, from: source, source: sourceChild, to: target, target: targetChild) || changed
                } else {
                    let targetChild = exists
                        ? try target.putObject(obj: targetObj, index: index, ty: type)
                        : try target.insertObject(obj: targetObj, index: index, ty: type)
                    try syncObject(type, from: source, source: sourceChild, to: target, target: targetChild)
                    changed = true
                }
            }
        }
        while target.length(obj: targetObj) > sourceLength {
            try target.delete(obj: targetObj, index: target.length(obj: targetObj) - 1)
            changed = true
        }
        return changed
    }

    @discardableResult
    func syncObject(_ type: ObjType, from source: Document, source sourceObj: ObjId, to target: Document, target targetObj: ObjId) throws -> Bool {
        switch type {
        case .Map:
            return try syncMap(from: source, source: sourceObj, to: target, target: targetObj)
        case .List:
            return try syncList(from: source, source: sourceObj, to: target, target: targetObj)
        case .Text:
            let text = try source.text(obj: sourceObj)
            guard try target.text(obj: targetObj) != text else { return false }
            try target.updateText(obj: targetObj, value: text)
            return true
        }
    }
}
